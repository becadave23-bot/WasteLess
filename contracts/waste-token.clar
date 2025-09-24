;; title: waste-token
;; version: 1.0.0
;; summary: WasteLess Token (WLT) - Reward token for food waste marketplace
;; description: SIP-010 compliant fungible token that incentivizes food redistribution

;; traits
;; SIP-010 trait implementation would go here in production

;; token definitions
(define-fungible-token waste-less-token)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u100))
(define-constant ERR_NOT_TOKEN_OWNER (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_TRANSFER_FAILED (err u103))
(define-constant ERR_MINT_FAILED (err u104))
(define-constant ERR_BURN_FAILED (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_UNAUTHORIZED_MINTER (err u107))

;; Token metadata
(define-constant TOKEN_NAME "WasteLess Token")
(define-constant TOKEN_SYMBOL "WLT")
(define-constant TOKEN_DECIMALS u6)
(define-constant TOKEN_URI "https://wasteless.io/token")

;; Initial supply configuration
(define-constant INITIAL_SUPPLY u1000000000000) ;; 1M tokens with 6 decimals
(define-constant MAX_SUPPLY u10000000000000) ;; 10M tokens max supply

;; data vars
(define-data-var contract-admin principal CONTRACT_OWNER)
(define-data-var token-uri (optional (string-utf8 256)) (some u"https://wasteless.io/token"))
(define-data-var total-supply uint u0)

;; data maps
(define-map authorized-minters principal bool)
(define-map token-balances principal uint)
(define-map allowances {owner: principal, spender: principal} uint)

;; Initialize contract with initial supply to contract owner
(begin
  (map-set authorized-minters CONTRACT_OWNER true)
  (unwrap-panic (ft-mint? waste-less-token INITIAL_SUPPLY CONTRACT_OWNER))
  (var-set total-supply INITIAL_SUPPLY)
)

;; public functions

;; SIP-010 standard functions
(define-public (transfer (amount uint) (sender principal) (recipient principal) (memo (optional (buff 34))))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (or (is-eq tx-sender sender) (is-eq contract-caller sender)) ERR_NOT_TOKEN_OWNER)
    (asserts! (>= (ft-get-balance waste-less-token sender) amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-transfer? waste-less-token amount sender recipient))
    (match memo to-print (print to-print) 0x)
    (ok true)
  )
)

(define-public (get-name)
  (ok TOKEN_NAME)
)

(define-public (get-symbol)
  (ok TOKEN_SYMBOL)
)

(define-public (get-decimals)
  (ok TOKEN_DECIMALS)
)

(define-public (get-balance (who principal))
  (ok (ft-get-balance waste-less-token who))
)

(define-public (get-total-supply)
  (ok (var-get total-supply))
)

(define-public (get-token-uri)
  (ok (var-get token-uri))
)

;; Administrative functions
(define-public (set-token-uri (new-uri (optional (string-utf8 256))))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_OWNER_ONLY)
    (var-set token-uri new-uri)
    (ok true)
  )
)

(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_OWNER_ONLY)
    (var-set contract-admin new-admin)
    (ok true)
  )
)


;; Minting functions
(define-public (add-authorized-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_OWNER_ONLY)
    (map-set authorized-minters minter true)
    (ok true)
  )
)

(define-public (remove-authorized-minter (minter principal))
  (begin
    (asserts! (is-eq tx-sender (var-get contract-admin)) ERR_OWNER_ONLY)
    (map-delete authorized-minters minter)
    (ok true)
  )
)

(define-public (mint (amount uint) (recipient principal))
  (let 
    (
      (current-supply (var-get total-supply))
      (new-supply (+ current-supply amount))
    )
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (default-to false (map-get? authorized-minters tx-sender)) ERR_UNAUTHORIZED_MINTER)
    (asserts! (<= new-supply MAX_SUPPLY) (err u109))
    (try! (ft-mint? waste-less-token amount recipient))
    (var-set total-supply new-supply)
    (print {action: "mint", amount: amount, recipient: recipient, new-supply: new-supply})
    (ok true)
  )
)

(define-public (burn (amount uint) (owner principal))
  (begin
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (or (is-eq tx-sender owner) (default-to false (map-get? authorized-minters tx-sender))) ERR_NOT_TOKEN_OWNER)
    (asserts! (>= (ft-get-balance waste-less-token owner) amount) ERR_INSUFFICIENT_BALANCE)
    (try! (ft-burn? waste-less-token amount owner))
    (var-set total-supply (- (var-get total-supply) amount))
    (print {action: "burn", amount: amount, owner: owner})
    (ok true)
  )
)

;; Reward distribution function for marketplace
(define-public (distribute-rewards (provider principal) (receiver principal) (provider-reward uint) (receiver-reward uint))
  (let
    (
      (total-rewards (+ provider-reward receiver-reward))
      (current-supply (var-get total-supply))
      (new-supply (+ current-supply total-rewards))
    )
    (asserts! (> provider-reward u0) ERR_INVALID_AMOUNT)
    (asserts! (> receiver-reward u0) ERR_INVALID_AMOUNT)
    (asserts! (default-to false (map-get? authorized-minters tx-sender)) ERR_UNAUTHORIZED_MINTER)
    (asserts! (<= new-supply MAX_SUPPLY) (err u109))
    (try! (ft-mint? waste-less-token provider-reward provider))
    (try! (ft-mint? waste-less-token receiver-reward receiver))
    (var-set total-supply new-supply)
    (print {action: "distribute-rewards", provider: provider, receiver: receiver, provider-reward: provider-reward, receiver-reward: receiver-reward})
    (ok true)
  )
)

;; read only functions
(define-read-only (is-authorized-minter (minter principal))
  (default-to false (map-get? authorized-minters minter))
)

(define-read-only (get-contract-admin)
  (var-get contract-admin)
)

(define-read-only (get-max-supply)
  MAX_SUPPLY
)

;; private functions
(define-private (is-valid-principal (principal-to-check principal))
  (not (is-eq principal-to-check 'SP000000000000000000002Q6VF78))
)
