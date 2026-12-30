# Corrections de la page `/staking`

Document destiné à Honorine : ce qui a changé dans la page de staking, et pourquoi.

- **Branche :** `rotimi/pefund-frontend` uniquement
- **Autorisation :** Hospice, 30/12/2026
- **Contrats `.sol` :** aucun changement

## En bref

Les adresses du token et du TokenFarm écrites dans le code ne correspondaient à **aucun contrat sur Sepolia**.
Or une transaction envoyée à une adresse vide réussit sans rien faire : la page pouvait donc afficher
« Félicitations ! Tokens stakés avec succès » alors que rien n'était staké.

La page utilise maintenant les contrats de `map.json` et n'affiche que des données lues sur la blockchain,
sauf l'APY, le minimum et le délai de 24 h (voir « Décisions de Hospice »).

## Où se trouve quoi

| Fichier | Rôle |
|---|---|
| `front_end/src/constants/staking.ts` (nouveau) | Adresses et ABI du staking : **le seul endroit** où les choisir |
| `front_end/src/constants/tokens.ts` | Tokens proposés dans la page (GLD seul) |
| `front_end/src/hooks/useWeb3.ts` | Lectures et transactions |
| `front_end/src/components/Staking.tsx` | Affichage |

## Ce qui a changé

### Adresses et données

| Avant | Maintenant | Pourquoi |
|---|---|---|
| Adresses écrites dans `useWeb3.ts` et `tokens.ts` | Première adresse de `TokenFarm` et de `GoldenToken` dans `map.json` | Les anciennes adresses sont vides ; `map.json` suit les déploiements |
| Token « DAPP » | GLD (Golden Token) | C'est le token du projet, et le TokenFarm l'accepte |
| ABI recopiée à la main | ABI générée par Brownie (`TokenFarm.json`) | Une fonction de l'ancienne ABI n'existe pas dans le contrat |
| 18 décimales supposées | `decimals()` lu sur le token | Tous les tokens n'ont pas 18 décimales (USDC : 6) |
| 2,5 ETH et 500 USDT stakés (fictifs) | `stakingBalance` | Vraies données |
| Prix absent (« NaN USD ») | `getTokenEthPrice` | Malgré son nom, cette fonction renvoie ici un prix en dollars |
| Historique fictif, faux liens | Événements `TokenStaked` et `TokenUnstaked`, liens Etherscan | Vraies données |
| Erreur de lecture affichée « 0 » | « — » ou un message, avec « Réessayer » | Un faux zéro fait croire que les fonds ont disparu |

Retirées, car rien dans le contrat ne leur correspond : l'action « Claimed » et la pagination.

### Transactions

- Avant d'ouvrir MetaMask, la page vérifie le réseau, le token accepté, le solde et la limite du contrat
  (100 000 tokens par utilisateur). L'utilisateur ne paie plus de gas pour une transaction vouée à l'échec.
- Le token envoyé est celui qui est sélectionné, et non plus une adresse fixe.
- L'autorisation (`approve`) porte sur le montant exact ; elle est sautée si elle existe déjà.
- Un double clic n'envoie plus deux transactions.
- « Unstake » fonctionne. Il s'appelle « Unstake All », car le contrat rend toujours la totalité.
- Les résultats s'affichent dans la page, et non plus dans des fenêtres `alert`.

### Bugs d'interface

| Bug | Cause | Correction |
|---|---|---|
| Erreur au clic sur « MAX » | Le token n'avait pas de champ `balance` | Solde lu sur la blockchain ; bouton inactif s'il est inconnu |
| L'alerte de mauvais réseau disparaît | Elle se ferme après 6 secondes dans la barre du haut | Bandeau permanent, comme sur `/invest` |
| Bouton bleu cliquable pendant que MetaMask attend | L'état de connexion n'était pas utilisé | Bouton inactif, « En attente de MetaMask… » |
| Sélecteur sans nom | Aucun token choisi au départ | GLD sélectionné par défaut |
| Blocs gris sans fin | Ils attendaient une connexion qui pouvait ne jamais venir | Affichés seulement pendant une lecture, 15 secondes maximum par lecture |

## Décisions de Hospice

### Déploiement officiel

C'est celui de sa branche `update-smartcontract`. Vérifié le 30/12/2026 : `map.json` y est identique au nôtre.

| Contrat (Sepolia) | Adresse |
|---|---|
| TokenFarm | `0xAefFB926C550f03852D9483494133573d1C7cBaD` |
| GoldenToken | `0xd7B33bAAe30Bae3536611C5Df7996803c149644f` |

Pour en changer, il suffit de modifier `constants/staking.ts` ou `map.json`. Les deux adresses vont ensemble :
`goldenToken()` du TokenFarm doit renvoyer l'adresse du GoldenToken.

### APY, minimum et délai de 24 h

Hospice a demandé ces trois informations : elles restent affichées. `TokenFarm.sol` n'en applique aucune.

| Règle | Dans la page | Dans le contrat |
|---|---|---|
| Délai de 24 h avant retrait | **Bloqué** | Rien : retrait immédiat possible |
| Minimum de 0,01 ETH | Affiché seulement | Tout montant supérieur à zéro est accepté |
| APY de 12,5 % | Affiché seulement | Aucun calcul d'APY |

### Fonctionnement du blocage de 24 h

- « Unstake All » reste inactif pendant 24 h après le **dernier** stake. Un nouveau stake relance donc le délai
  pour la totalité, car le contrat ne permet pas de retrait partiel.
- La colonne « Status » affiche « Ready » ou le temps restant (par exemple « 22h 51min left »).
- Les dates viennent de la blockchain : celle du bloc du dernier événement `TokenStaked` et celle du dernier bloc.
  Changer l'heure de l'ordinateur ne change rien.
- À la fin du délai, la page relit la blockchain avant de débloquer.
- Le délai est revérifié au clic, avant d'ouvrir MetaMask.
- Si la lecture échoue, le retrait **reste bloqué** et un bouton « Réessayer » apparaît.

> **Attention : ce blocage est contournable.** Il n'existe que dans la page web. Une personne peut appeler
> `unstakeTokens` directement sur le contrat, par exemple depuis Etherscan ou un script, et retirer ses tokens
> tout de suite. Seule une modification de `TokenFarm.sol`, suivie d'un nouveau déploiement, rendrait
> la règle obligatoire. Ce blocage informe l'utilisateur, ce n'est pas une sécurité.

## Limites connues

- **GLD seul.** Le TokenFarm accepte trois autres tokens, avec deux problèmes :
  - celui configuré comme « USDT » est en réalité **LINK** (voir ci-dessous) ;
  - un staker en USDC ne recevrait presque aucune récompense, à cause de ses 6 décimales (calcul du contrat).
- **Prix du GLD.** Le contrat utilise le prix de l'USDC (environ 1 $) : ce n'est pas un vrai cours du GLD.
- **Historique partiel.** La page remonte au plus à 50 000 blocs (environ 7 jours) et s'arrête plus tôt si le
  fournisseur RPC refuse. Elle affiche toujours la date de début. Un historique complet demanderait un service dédié.
- **Fonctions d'administration** de `useWeb3.ts` (`addAllowedToken`, `distributeRewardsToAll`, `isAdmin`) :
  non modifiées, non testées et utilisées par aucune page. `addAllowedToken` envoie deux paramètres alors que le
  contrat en attend un : elle échouera.

## Pourquoi « USDT » est en réalité LINK

L'erreur vient de **`brownie-config.yaml`**, pas du front ni du code des contrats. Dans la section `sepolia`,
le commit `631c518` (25/03/2026) a renommé la ligne `link_token` en `usdt_token` **sans changer l'adresse** :
`0x6B904451abABB342D2b787C5126C6361dD815246`, qui est le token LINK de Chainlink.

`deploy.py` a ensuite utilisé cette adresse, d'où deux effets sur les contrats déployés :

- le TokenFarm accepte LINK et le valorise à environ 1 $, alors que le cours Chainlink de LINK était d'environ
  7,51 $ le 30/12/2026. Le flux de prix configuré pour l'USDT est d'ailleurs celui du DAI (« DAI / USD ») ;
- GoldenPEFund a LINK dans sa liste de stablecoins. Sans effet sur les dépôts, qui n'utilisent que l'USDC.

La page n'est pas touchée, car elle ne propose que GLD. Rien n'a été corrigé ici : il faut la bonne adresse dans
`brownie-config.yaml`, puis des transactions du propriétaire des contrats. Un nouveau déploiement n'est pas
nécessaire : `removeAllowedToken`, `addAllowedTokens` et `setPriceFeedContract` suffisent pour le TokenFarm,
`removeWhitelistedStablecoin` et `addWhitelistedStablecoin` pour GoldenPEFund.

## Fusion avec `api-integration-sequel`

Ta branche contient déjà une partie de ce travail. Les noms `getStakingBalance`, `getStakingEvents` et
`unstakeTokens` viennent de ta version de `useWeb3.ts`, pour faciliter la fusion.

À surveiller :

1. **`map.json`** : ta branche utilise un autre couple de contrats (`0x3280…dFfD` et `0xD659…2E71`), qui existe
   aussi. L'adresse placée en premier décide du contrat utilisé : garder le `map.json` de `update-smartcontract`.
2. **`Staking.tsx`, `useWeb3.ts` et `tokens.ts`** seront en conflit.
3. **Routes** : ta branche utilise `/earn/staking` et n'a plus de route `/staking`. Si `/earn/staking` remplace
   cette page, il faut y reporter surtout les vérifications avant transaction, le blocage de 24 h et les décimales : `stakeTokens` y
   suppose encore 18 décimales.

## Vérifications faites

La page a été testée dans Chrome avec un **MetaMask simulé** : lectures sur Sepolia, transactions interceptées.
Aucune vraie transaction n'a été envoyée. Un stake et un retrait réels restent à tester avec un vrai wallet.
