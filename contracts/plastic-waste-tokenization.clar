;; Ocean Plastic Recovery Network - Plastic Waste Tokenization Contract
;; Converts collected ocean plastic waste into tradeable tokens based on weight, type, and location

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INVALID_PLASTIC_TYPE (err u102))
(define-constant ERR_COLLECTION_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_TOKENIZED (err u104))
(define-constant ERR_INSUFFICIENT_BALANCE (err u105))

;; Token multipliers based on plastic type (per gram)
(define-constant PLASTIC_TYPE_PET u10)      ;; PET bottles - 10 tokens per gram
(define-constant PLASTIC_TYPE_HDPE u8)      ;; HDPE containers - 8 tokens per gram
(define-constant PLASTIC_TYPE_PVC u6)       ;; PVC materials - 6 tokens per gram
(define-constant PLASTIC_TYPE_LDPE u4)      ;; LDPE bags - 4 tokens per gram
(define-constant PLASTIC_TYPE_PP u5)        ;; PP containers - 5 tokens per gram
(define-constant PLASTIC_TYPE_PS u3)        ;; PS disposables - 3 tokens per gram
(define-constant PLASTIC_TYPE_OTHER u2)     ;; Other plastics - 2 tokens per gram

;; Location bonus multipliers
(define-constant LOCATION_REMOTE u150)      ;; Remote ocean areas - 50% bonus
(define-constant LOCATION_COASTAL u120)     ;; Coastal areas - 20% bonus
(define-constant LOCATION_HARBOR u100)      ;; Harbor areas - no bonus

;; Data Variables
(define-data-var total-collections uint u0)
(define-data-var total-tokens-minted uint u0)
(define-data-var collection-counter uint u0)

;; Data Maps
(define-map plastic-collections
    uint                                    ;; collection-id
    {
        collector: principal,
        weight-grams: uint,
        plastic-type: uint,
        location-type: uint,
        collection-timestamp: uint,
        latitude: int,
        longitude: int,
        tokenized: bool,
        tokens-earned: uint,
        verification-status: (string-ascii 20)
    }
)

(define-map token-balances
    principal                               ;; user address
    uint                                    ;; token balance
)

(define-map collector-stats
    principal                               ;; collector address
    {
        total-collections: uint,
        total-weight: uint,
        total-tokens-earned: uint,
        first-collection: uint,
        last-collection: uint
    }
)

(define-map verified-collectors
    principal                               ;; collector address
    {
        verification-level: uint,           ;; 1=basic, 2=advanced, 3=expert
        verification-date: uint,
        verification-authority: principal
    }
)

;; Public Functions

;; Register a new plastic waste collection
(define-public (register-collection 
    (weight-grams uint)
    (plastic-type uint)
    (location-type uint)
    (latitude int)
    (longitude int)
)
    (let
        (
            (collection-id (+ (var-get collection-counter) u1))
            (timestamp collection-id)
        )
        ;; Validate inputs
        (asserts! (> weight-grams u0) ERR_INVALID_AMOUNT)
        (asserts! (<= plastic-type u7) ERR_INVALID_PLASTIC_TYPE)
        (asserts! (<= location-type u3) ERR_INVALID_PLASTIC_TYPE)
        
        ;; Store collection data
        (map-set plastic-collections collection-id
            {
                collector: tx-sender,
                weight-grams: weight-grams,
                plastic-type: plastic-type,
                location-type: location-type,
                collection-timestamp: timestamp,
                latitude: latitude,
                longitude: longitude,
                tokenized: false,
                tokens-earned: u0,
                verification-status: "pending"
            }
        )
        
        ;; Update counters
        (var-set collection-counter collection-id)
        (var-set total-collections (+ (var-get total-collections) u1))
        
        ;; Update collector stats
        (update-collector-stats tx-sender weight-grams timestamp)
        
        (ok collection-id)
    )
)

;; Tokenize verified plastic collection
(define-public (tokenize-collection (collection-id uint))
    (let
        (
            (collection-data (unwrap! (map-get? plastic-collections collection-id) ERR_COLLECTION_NOT_FOUND))
            (tokens-to-mint (calculate-tokens collection-data))
        )
        ;; Verify collection exists and not already tokenized
        (asserts! (not (get tokenized collection-data)) ERR_ALREADY_TOKENIZED)
        (asserts! (is-eq (get verification-status collection-data) "verified") ERR_UNAUTHORIZED)
        
        ;; Update collection status
        (map-set plastic-collections collection-id
            (merge collection-data {
                tokenized: true,
                tokens-earned: tokens-to-mint
            })
        )
        
        ;; Mint tokens to collector
        (mint-tokens (get collector collection-data) tokens-to-mint)
        
        ;; Update global stats
        (var-set total-tokens-minted (+ (var-get total-tokens-minted) tokens-to-mint))
        
        (ok tokens-to-mint)
    )
)

;; Verify a collection (only contract owner)
(define-public (verify-collection (collection-id uint) (status (string-ascii 20)))
    (let
        (
            (collection-data (unwrap! (map-get? plastic-collections collection-id) ERR_COLLECTION_NOT_FOUND))
        )
        ;; Only owner can verify
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        ;; Update verification status
        (map-set plastic-collections collection-id
            (merge collection-data {
                verification-status: status
            })
        )
        
        (ok true)
    )
)

;; Transfer tokens between users
(define-public (transfer-tokens (recipient principal) (amount uint))
    (let
        (
            (sender-balance (get-token-balance tx-sender))
        )
        ;; Check sufficient balance
        (asserts! (>= sender-balance amount) ERR_INSUFFICIENT_BALANCE)
        
        ;; Update balances
        (map-set token-balances tx-sender (- sender-balance amount))
        (map-set token-balances recipient (+ (get-token-balance recipient) amount))
        
        (ok amount)
    )
)

;; Register verified collector
(define-public (register-verified-collector (collector principal) (level uint))
    (begin
        ;; Only contract owner can verify collectors
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (<= level u3) ERR_INVALID_AMOUNT)
        
        (map-set verified-collectors collector
            {
                verification-level: level,
                verification-date: (var-get collection-counter),
                verification-authority: tx-sender
            }
        )
        
        (ok true)
    )
)

;; Read-only Functions

;; Get collection details
(define-read-only (get-collection (collection-id uint))
    (map-get? plastic-collections collection-id)
)

;; Get token balance for a user
(define-read-only (get-token-balance (user principal))
    (default-to u0 (map-get? token-balances user))
)

;; Get collector statistics
(define-read-only (get-collector-stats (collector principal))
    (map-get? collector-stats collector)
)

;; Get verified collector info
(define-read-only (get-verified-collector (collector principal))
    (map-get? verified-collectors collector)
)

;; Get global statistics
(define-read-only (get-global-stats)
    {
        total-collections: (var-get total-collections),
        total-tokens-minted: (var-get total-tokens-minted),
        collection-counter: (var-get collection-counter)
    }
)

;; Calculate tokens for a collection preview
(define-read-only (calculate-tokens-preview (weight-grams uint) (plastic-type uint) (location-type uint))
    (let
        (
            (base-rate (get-plastic-type-rate plastic-type))
            (location-multiplier (get-location-multiplier location-type))
            (base-tokens (* weight-grams base-rate))
        )
        (/ (* base-tokens location-multiplier) u100)
    )
)

;; Private Functions

;; Calculate tokens earned for a collection
(define-private (calculate-tokens (collection-data (tuple (collector principal) (weight-grams uint) (plastic-type uint) (location-type uint) (collection-timestamp uint) (latitude int) (longitude int) (tokenized bool) (tokens-earned uint) (verification-status (string-ascii 20)))))
    (let
        (
            (base-rate (get-plastic-type-rate (get plastic-type collection-data)))
            (location-multiplier (get-location-multiplier (get location-type collection-data)))
            (base-tokens (* (get weight-grams collection-data) base-rate))
        )
        (/ (* base-tokens location-multiplier) u100)
    )
)

;; Get plastic type token rate
(define-private (get-plastic-type-rate (plastic-type uint))
    (if (is-eq plastic-type u1) PLASTIC_TYPE_PET
        (if (is-eq plastic-type u2) PLASTIC_TYPE_HDPE
            (if (is-eq plastic-type u3) PLASTIC_TYPE_PVC
                (if (is-eq plastic-type u4) PLASTIC_TYPE_LDPE
                    (if (is-eq plastic-type u5) PLASTIC_TYPE_PP
                        (if (is-eq plastic-type u6) PLASTIC_TYPE_PS
                            PLASTIC_TYPE_OTHER
                        )
                    )
                )
            )
        )
    )
)

;; Get location multiplier
(define-private (get-location-multiplier (location-type uint))
    (if (is-eq location-type u1) LOCATION_REMOTE
        (if (is-eq location-type u2) LOCATION_COASTAL
            LOCATION_HARBOR
        )
    )
)

;; Mint tokens to user
(define-private (mint-tokens (recipient principal) (amount uint))
    (map-set token-balances recipient (+ (get-token-balance recipient) amount))
)

;; Update collector statistics
(define-private (update-collector-stats (collector principal) (weight uint) (timestamp uint))
    (let
        (
            (existing-stats (map-get? collector-stats collector))
        )
        (match existing-stats
            stats
                (map-set collector-stats collector
                    {
                        total-collections: (+ (get total-collections stats) u1),
                        total-weight: (+ (get total-weight stats) weight),
                        total-tokens-earned: (get total-tokens-earned stats),
                        first-collection: (get first-collection stats),
                        last-collection: timestamp
                    }
                )
            ;; First time collector
            (map-set collector-stats collector
                {
                    total-collections: u1,
                    total-weight: weight,
                    total-tokens-earned: u0,
                    first-collection: timestamp,
                    last-collection: timestamp
                }
            )
        )
    )
)