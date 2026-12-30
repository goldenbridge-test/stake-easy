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
sauf les trois valeurs de la section « En attente de décision ».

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

Retirés, car rien dans le contrat ne leur correspond : l'action « Claimed », la pagination et la colonne
« Status » (Ready / Cooldown).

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

## En attente de décision

### APY, minimum et délai de 24 h

La page affiche toujours, **sans changement** :

- « Minimum stake: 0.01 ETH »
- « Cooldown period: 24 hours », et la case à cocher obligatoire
- « Current APY: 12.5% »

**`TokenFarm.sol` n'applique aucune de ces règles** : il accepte tout montant supérieur à zéro, permet de
retirer immédiatement et ne calcule pas d'APY. Hospice doit décider s'il faut les retirer.
Dans `Staking.tsx`, un commentaire `TODO` signale l'endroit.

### Déploiement officiel

La page utilise ces contrats Sepolia, à confirmer par Hospice :

| Contrat | Adresse |
|---|---|
| TokenFarm | `0xAefFB926C550f03852D9483494133573d1C7cBaD` |
| GoldenToken | `0xd7B33bAAe30Bae3536611C5Df7996803c149644f` |

Pour en changer, il suffit de modifier `constants/staking.ts` ou `map.json`. Les deux adresses vont ensemble :
`goldenToken()` du TokenFarm doit renvoyer l'adresse du GoldenToken.

## Limites connues

- **GLD seul.** Le TokenFarm accepte trois autres tokens, avec deux problèmes de déploiement ou de contrat :
  - celui configuré comme « USDT » est en réalité **LINK**, valorisé au prix de l'USDT ;
  - un staker en USDC ne recevrait presque aucune récompense, à cause de ses 6 décimales.
- **Prix du GLD.** Le contrat utilise le prix de l'USDC (environ 1 $) : ce n'est pas un vrai cours du GLD.
- **Historique partiel.** La page remonte au plus à 50 000 blocs (environ 7 jours) et s'arrête plus tôt si le
  fournisseur RPC refuse. Elle affiche toujours la date de début. Un historique complet demanderait un service dédié.
- **Fonctions d'administration** de `useWeb3.ts` (`addAllowedToken`, `distributeRewardsToAll`, `isAdmin`) :
  non modifiées, non testées et utilisées par aucune page. `addAllowedToken` envoie deux paramètres alors que le
  contrat en attend un : elle échouera.

## Fusion avec `api-integration-sequel`

Ta branche contient déjà une partie de ce travail. Les noms `getStakingBalance`, `getStakingEvents` et
`unstakeTokens` viennent de ta version de `useWeb3.ts`, pour faciliter la fusion.

À surveiller :

1. **`map.json`** : ta branche utilise un autre couple de contrats (`0x3280…dFfD` et `0xD659…2E71`), qui existe
   aussi. L'adresse placée en premier décide du contrat utilisé : choisir avec Hospice avant de fusionner.
2. **`Staking.tsx`, `useWeb3.ts` et `tokens.ts`** seront en conflit.
3. **Routes** : ta branche utilise `/earn/staking` et n'a plus de route `/staking`. Si `/earn/staking` remplace
   cette page, il faut y reporter surtout les vérifications avant transaction et les décimales : `stakeTokens` y
   suppose encore 18 décimales.

## Vérifications faites

La page a été testée dans Chrome avec un **MetaMask simulé** : lectures sur Sepolia, transactions interceptées.
Aucune vraie transaction n'a été envoyée. Un stake et un retrait réels restent à tester avec un vrai wallet.
