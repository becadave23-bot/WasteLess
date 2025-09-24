;; title: waste-marketplace
;; version: 1.0.0
;; summary: WasteLess Food Waste Marketplace - Core marketplace for food redistribution
;; description: Decentralized marketplace connecting food providers with receivers, featuring token rewards

;; traits
;; (No external traits required for this version)

;; token definitions
;; (Token handled by separate waste-token contract)

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_OWNER_ONLY (err u200))
(define-constant ERR_NOT_FOUND (err u201))
(define-constant ERR_UNAUTHORIZED (err u202))
(define-constant ERR_INVALID_AMOUNT (err u203))
(define-constant ERR_EXPIRED (err u204))
(define-constant ERR_ALREADY_CLAIMED (err u205))
(define-constant ERR_INSUFFICIENT_COLLATERAL (err u206))
(define-constant ERR_INVALID_EXPIRATION (err u207))
(define-constant ERR_MARKETPLACE_PAUSED (err u208))
(define-constant ERR_SELF_CLAIM (err u209))
(define-constant ERR_INVALID_STATUS (err u210))
(define-constant ERR_ALREADY_COMPLETED (err u211))

;; Food listing status constants
(define-constant STATUS_AVAILABLE u0)
(define-constant STATUS_CLAIMED u1)
(define-constant STATUS_COMPLETED u2)
(define-constant STATUS_EXPIRED u3)
(define-constant STATUS_CANCELLED u4)

;; Reward configuration
(define-constant PROVIDER_REWARD_BASE u100000) ;; 0.1 WLT with 6 decimals
(define-constant RECEIVER_REWARD_BASE u50000)  ;; 0.05 WLT with 6 decimals
(define-constant REPUTATION_BONUS u10000)      ;; 0.01 WLT bonus per reputation point
(define-constant MIN_COLLATERAL_AMOUNT u1000000) ;; 1 STX in microSTX

;; Time constants (in blocks)
(define-constant MIN_LISTING_DURATION u144)    ;; ~24 hours (10min blocks)
(define-constant MAX_LISTING_DURATION u4320)   ;; ~30 days
(define-constant COMPLETION_WINDOW u72)        ;; ~12 hours to complete after claim

;; data vars
(define-data-var marketplace-admin principal CONTRACT_OWNER)
(define-data-var is-paused bool false)
(define-data-var next-listing-id uint u1)
(define-data-var total-listings uint u0)
(define-data-var total-completed uint u0)
(define-data-var waste-token-contract (optional principal) none)

;; data maps

;; Food listing structure
(define-map food-listings uint {
  provider: principal,
  title: (string-ascii 64),
  description: (string-ascii 256),
  quantity: uint,
  unit: (string-ascii 16),
  expiration-block: uint,
  pickup-location: (string-ascii 128),
  pickup-instructions: (string-ascii 256),
  status: uint,
  created-at: uint,
  claimed-by: (optional principal),
  claimed-at: (optional uint),
  completed-at: (optional uint),
  provider-collateral: uint
})

;; Provider profiles
(define-map provider-profiles principal {
  name: (string-ascii 64),
  description: (string-ascii 256),
  location: (string-ascii 128),
  contact-info: (string-ascii 128),
  reputation-score: uint,
  total-donations: uint,
  total-completed: uint,
  is-verified: bool,
  created-at: uint,
  collateral-deposited: uint
})

;; Receiver profiles
(define-map receiver-profiles principal {
  name: (string-ascii 64),
  description: (string-ascii 256),
  organization-type: (string-ascii 32),
  contact-info: (string-ascii 128),
  reputation-score: uint,
  total-claims: uint,
  total-completed: uint,
  is-verified: bool,
  created-at: uint
})

;; Active listings by provider
(define-map provider-active-listings principal (list 50 uint))

;; Claimed listings by receiver
(define-map receiver-claimed-listings principal (list 50 uint))

;; Completion tracking
(define-map completion-records {listing-id: uint} {
  provider: principal,
  receiver: principal,
  completed-at: uint,
  provider-rating: (optional uint),
  receiver-rating: (optional uint),
  notes: (string-ascii 256)
})

;; Emergency pause functionality
(define-data-var emergency-contacts (list 5 principal) (list CONTRACT_OWNER))

;; public functions

;; Administrative functions
(define-public (set-marketplace-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get marketplace-admin)) ERR_OWNER_ONLY)
    (var-set marketplace-admin new-admin)
    (ok true)
  )
)

(define-public (pause-marketplace)
  (begin
    (asserts! (is-eq tx-sender (var-get marketplace-admin)) ERR_OWNER_ONLY)
    (var-set is-paused true)
    (ok true)
  )
)

(define-public (unpause-marketplace)
  (begin
    (asserts! (is-eq tx-sender (var-get marketplace-admin)) ERR_OWNER_ONLY)
    (var-set is-paused false)
    (ok true)
  )
)

(define-public (set-waste-token-contract (token-contract principal))
  (begin
    (asserts! (is-eq tx-sender (var-get marketplace-admin)) ERR_OWNER_ONLY)
    (var-set waste-token-contract (some token-contract))
    (ok true)
  )
)

;; Provider functions
(define-public (register-provider (name (string-ascii 64)) (description (string-ascii 256)) (location (string-ascii 128)) (contact-info (string-ascii 128)))
  (let 
    (
      (provider tx-sender)
      (current-block stacks-block-height)
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (is-none (map-get? provider-profiles provider)) (err u212))
    (map-set provider-profiles provider {
      name: name,
      description: description,
      location: location,
      contact-info: contact-info,
      reputation-score: u0,
      total-donations: u0,
      total-completed: u0,
      is-verified: false,
      created-at: current-block,
      collateral-deposited: u0
    })
    (print {action: "provider-registered", provider: provider, name: name})
    (ok true)
  )
)

(define-public (deposit-collateral)
  (let
    (
      (provider tx-sender)
      (collateral-amount (stx-get-balance provider))
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (is-some (map-get? provider-profiles provider)) ERR_NOT_FOUND)
    (asserts! (>= collateral-amount MIN_COLLATERAL_AMOUNT) ERR_INSUFFICIENT_COLLATERAL)
    
    ;; Transfer STX as collateral (simplified - in production would use proper escrow)
    (try! (stx-transfer? MIN_COLLATERAL_AMOUNT provider (as-contract tx-sender)))
    
    ;; Update provider profile
    (map-set provider-profiles provider 
      (merge (unwrap-panic (map-get? provider-profiles provider))
        {collateral-deposited: (+ (get collateral-deposited (unwrap-panic (map-get? provider-profiles provider))) MIN_COLLATERAL_AMOUNT)}
      )
    )
    (ok true)
  )
)

(define-public (create-food-listing 
    (title (string-ascii 64)) 
    (description (string-ascii 256)) 
    (quantity uint) 
    (unit (string-ascii 16))
    (expiration-blocks uint)
    (pickup-location (string-ascii 128))
    (pickup-instructions (string-ascii 256))
  )
  (let 
    (
      (listing-id (var-get next-listing-id))
      (provider tx-sender)
      (current-block stacks-block-height)
      (expiration-block (+ current-block expiration-blocks))
      (provider-profile (unwrap! (map-get? provider-profiles provider) ERR_NOT_FOUND))
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (> quantity u0) ERR_INVALID_AMOUNT)
    (asserts! (>= expiration-blocks MIN_LISTING_DURATION) ERR_INVALID_EXPIRATION)
    (asserts! (<= expiration-blocks MAX_LISTING_DURATION) ERR_INVALID_EXPIRATION)
    (asserts! (> (get collateral-deposited provider-profile) u0) ERR_INSUFFICIENT_COLLATERAL)
    
    ;; Create listing
    (map-set food-listings listing-id {
      provider: provider,
      title: title,
      description: description,
      quantity: quantity,
      unit: unit,
      expiration-block: expiration-block,
      pickup-location: pickup-location,
      pickup-instructions: pickup-instructions,
      status: STATUS_AVAILABLE,
      created-at: current-block,
      claimed-by: none,
      claimed-at: none,
      completed-at: none,
      provider-collateral: MIN_COLLATERAL_AMOUNT
    })
    
    ;; Update provider stats
    (map-set provider-profiles provider
      (merge provider-profile {total-donations: (+ (get total-donations provider-profile) u1)})
    )
    
    ;; Update global counters
    (var-set next-listing-id (+ listing-id u1))
    (var-set total-listings (+ (var-get total-listings) u1))
    
    ;; Add to provider's active listings
    (update-provider-active-listings provider listing-id)
    
    (print {action: "listing-created", listing-id: listing-id, provider: provider, title: title, expiration-block: expiration-block})
    (ok listing-id)
  )
)

;; Receiver functions
(define-public (register-receiver (name (string-ascii 64)) (description (string-ascii 256)) (organization-type (string-ascii 32)) (contact-info (string-ascii 128)))
  (let 
    (
      (receiver tx-sender)
      (current-block stacks-block-height)
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (is-none (map-get? receiver-profiles receiver)) (err u213))
    (map-set receiver-profiles receiver {
      name: name,
      description: description,
      organization-type: organization-type,
      contact-info: contact-info,
      reputation-score: u0,
      total-claims: u0,
      total-completed: u0,
      is-verified: false,
      created-at: current-block
    })
    (print {action: "receiver-registered", receiver: receiver, name: name})
    (ok true)
  )
)

(define-public (claim-food-listing (listing-id uint))
  (let 
    (
      (receiver tx-sender)
      (current-block stacks-block-height)
      (listing (unwrap! (map-get? food-listings listing-id) ERR_NOT_FOUND))
      (receiver-profile (unwrap! (map-get? receiver-profiles receiver) ERR_NOT_FOUND))
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (is-eq (get status listing) STATUS_AVAILABLE) ERR_INVALID_STATUS)
    (asserts! (< current-block (get expiration-block listing)) ERR_EXPIRED)
    (asserts! (not (is-eq receiver (get provider listing))) ERR_SELF_CLAIM)
    
    ;; Update listing status
    (map-set food-listings listing-id
      (merge listing {
        status: STATUS_CLAIMED,
        claimed-by: (some receiver),
        claimed-at: (some current-block)
      })
    )
    
    ;; Update receiver stats
    (map-set receiver-profiles receiver
      (merge receiver-profile {total-claims: (+ (get total-claims receiver-profile) u1)})
    )
    
    ;; Add to receiver's claimed listings
    (update-receiver-claimed-listings receiver listing-id)
    
    (print {action: "listing-claimed", listing-id: listing-id, receiver: receiver, provider: (get provider listing)})
    (ok true)
  )
)

(define-public (complete-food-transfer (listing-id uint) (notes (string-ascii 256)))
  (let 
    (
      (current-block stacks-block-height)
      (listing (unwrap! (map-get? food-listings listing-id) ERR_NOT_FOUND))
      (provider (get provider listing))
      (receiver (unwrap! (get claimed-by listing) ERR_NOT_FOUND))
      (claimed-at (unwrap! (get claimed-at listing) ERR_NOT_FOUND))
    )
    (asserts! (not (var-get is-paused)) ERR_MARKETPLACE_PAUSED)
    (asserts! (is-eq (get status listing) STATUS_CLAIMED) ERR_INVALID_STATUS)
    (asserts! (or (is-eq tx-sender provider) (is-eq tx-sender receiver)) ERR_UNAUTHORIZED)
    (asserts! (< (- current-block claimed-at) COMPLETION_WINDOW) ERR_EXPIRED)
    
    ;; Update listing status
    (map-set food-listings listing-id
      (merge listing {
        status: STATUS_COMPLETED,
        completed-at: (some current-block)
      })
    )
    
    ;; Record completion
    (map-set completion-records {listing-id: listing-id} {
      provider: provider,
      receiver: receiver,
      completed-at: current-block,
      provider-rating: none,
      receiver-rating: none,
      notes: notes
    })
    
    ;; Update completion counters
    (var-set total-completed (+ (var-get total-completed) u1))
    
    ;; Update provider and receiver profiles
    (update-completion-stats provider receiver)
    
    ;; Distribute rewards (if token contract is set)
    (unwrap-panic (distribute-completion-rewards provider receiver listing-id))
    
    (print {action: "transfer-completed", listing-id: listing-id, provider: provider, receiver: receiver})
    (ok true)
  )
)

;; read only functions
(define-read-only (get-listing (listing-id uint))
  (map-get? food-listings listing-id)
)

(define-read-only (get-provider-profile (provider principal))
  (map-get? provider-profiles provider)
)

(define-read-only (get-receiver-profile (receiver principal))
  (map-get? receiver-profiles receiver)
)

(define-read-only (get-marketplace-stats)
  {
    total-listings: (var-get total-listings),
    total-completed: (var-get total-completed),
    success-rate: (if (> (var-get total-listings) u0) 
      (/ (* (var-get total-completed) u100) (var-get total-listings)) 
      u0
    ),
    is-paused: (var-get is-paused)
  }
)

(define-read-only (get-available-listings (offset uint) (limit uint))
  (let 
    (
      (max-id (var-get next-listing-id))
      (start-id (if (> offset u0) offset u1))
      (end-id (min (+ start-id limit) max-id))
    )
    (filter-available-listings start-id end-id)
  )
)

(define-read-only (is-listing-expired (listing-id uint))
  (match (map-get? food-listings listing-id)
    listing (>= stacks-block-height (get expiration-block listing))
    false
  )
)

(define-read-only (get-completion-record (listing-id uint))
  (map-get? completion-records {listing-id: listing-id})
)

;; private functions
(define-private (update-provider-active-listings (provider principal) (listing-id uint))
  (let 
    (
      (current-listings (default-to (list) (map-get? provider-active-listings provider)))
    )
    (map-set provider-active-listings provider (unwrap-panic (as-max-len? (append current-listings listing-id) u50)))
  )
)

(define-private (update-receiver-claimed-listings (receiver principal) (listing-id uint))
  (let 
    (
      (current-listings (default-to (list) (map-get? receiver-claimed-listings receiver)))
    )
    (map-set receiver-claimed-listings receiver (unwrap-panic (as-max-len? (append current-listings listing-id) u50)))
  )
)

(define-private (update-completion-stats (provider principal) (receiver principal))
  (let 
    (
      (provider-profile (unwrap-panic (map-get? provider-profiles provider)))
      (receiver-profile (unwrap-panic (map-get? receiver-profiles receiver)))
    )
    ;; Update provider stats
    (map-set provider-profiles provider
      (merge provider-profile {
        total-completed: (+ (get total-completed provider-profile) u1),
        reputation-score: (+ (get reputation-score provider-profile) u1)
      })
    )
    ;; Update receiver stats
    (map-set receiver-profiles receiver
      (merge receiver-profile {
        total-completed: (+ (get total-completed receiver-profile) u1),
        reputation-score: (+ (get reputation-score receiver-profile) u1)
      })
    )
  )
)

(define-private (calculate-rewards (provider principal) (receiver principal))
  (let 
    (
      (provider-profile (unwrap-panic (map-get? provider-profiles provider)))
      (receiver-profile (unwrap-panic (map-get? receiver-profiles receiver)))
      (provider-bonus (* (get reputation-score provider-profile) REPUTATION_BONUS))
      (receiver-bonus (* (get reputation-score receiver-profile) REPUTATION_BONUS))
    )
    {
      provider-reward: (+ PROVIDER_REWARD_BASE provider-bonus),
      receiver-reward: (+ RECEIVER_REWARD_BASE receiver-bonus)
    }
  )
)

(define-private (distribute-completion-rewards (provider principal) (receiver principal) (listing-id uint))
  (match (var-get waste-token-contract)
    token-contract 
      (let 
        (
          (rewards (calculate-rewards provider receiver))
        )
        ;; This would call the token contract's distribute-rewards function
        ;; For now, we'll just return ok since cross-contract calls are not implemented
        (print {action: "rewards-calculated", provider-reward: (get provider-reward rewards), receiver-reward: (get receiver-reward rewards)})
        (ok true)
      )
    (ok true)
  )
)

(define-private (filter-available-listings (start-id uint) (end-id uint))
  (let 
    (
      (listings (list))
    )
    ;; This would iterate through listings and filter available ones
    ;; Simplified implementation for now
    listings
  )
)

(define-private (min (a uint) (b uint))
  (if (<= a b) a b)
)
