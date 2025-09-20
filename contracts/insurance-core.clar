;; Trade Credit Insurance Core Contract
;; Provides core insurance functionality including policy creation, premium collection, and basic operations

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_POLICY (err u101))
(define-constant ERR_POLICY_EXPIRED (err u102))
(define-constant ERR_INSUFFICIENT_PAYMENT (err u103))
(define-constant ERR_POLICY_NOT_ACTIVE (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_POLICY_ALREADY_EXISTS (err u106))
(define-constant ERR_INVALID_DURATION (err u107))
(define-constant ERR_BUYER_LIMIT_EXCEEDED (err u108))

;; Policy Status Constants
(define-constant STATUS_DRAFT u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_EXPIRED u2)
(define-constant STATUS_CANCELLED u3)
(define-constant STATUS_CLAIMED u4)

;; Configuration Constants
(define-constant MAX_COVERAGE_AMOUNT u10000000) ;; 10 STX maximum coverage
(define-constant MIN_COVERAGE_AMOUNT u10000)    ;; 0.01 STX minimum coverage
(define-constant MAX_POLICY_DURATION u365)      ;; 365 days maximum
(define-constant MIN_POLICY_DURATION u1)        ;; 1 day minimum
(define-constant PLATFORM_FEE_RATE u100)        ;; 1% platform fee (100/10000)
(define-constant MAX_BUYER_POLICIES u10)        ;; Max 10 policies per buyer

;; Data Variables
(define-data-var next-policy-id uint u1)
(define-data-var total-policies-created uint u0)
(define-data-var total-premium-collected uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map policies
    uint ;; policy-id
    {
        seller: principal,
        buyer: principal,
        coverage-amount: uint,
        premium-amount: uint,
        policy-duration: uint,
        created-at: uint,
        expires-at: uint,
        status: uint,
        invoice-reference: (string-ascii 50),
        premium-paid: bool
    }
)

(define-map seller-policies
    principal ;; seller address
    (list 100 uint) ;; list of policy IDs
)

(define-map buyer-policies
    principal ;; buyer address
    (list 100 uint) ;; list of policy IDs
)

(define-map buyer-stats
    principal ;; buyer address
    {
        total-policies: uint,
        active-policies: uint,
        total-coverage: uint,
        risk-score: uint ;; 0-100 (higher = riskier)
    }
)

(define-map premium-escrow
    uint ;; policy-id
    {
        amount: uint,
        paid-at: uint,
        released: bool
    }
)

;; Private Functions

(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-policy-owner (policy-id uint))
    (match (map-get? policies policy-id)
        policy (is-eq tx-sender (get seller policy))
        false
    )
)

(define-private (calculate-platform-fee (amount uint))
    (/ (* amount PLATFORM_FEE_RATE) u10000)
)

(define-private (is-valid-coverage-amount (amount uint))
    (and (>= amount MIN_COVERAGE_AMOUNT) (<= amount MAX_COVERAGE_AMOUNT))
)

(define-private (is-valid-duration (duration uint))
    (and (>= duration MIN_POLICY_DURATION) (<= duration MAX_POLICY_DURATION))
)

(define-private (update-seller-policies (seller principal) (policy-id uint))
    (let ((current-policies (default-to (list) (map-get? seller-policies seller))))
        (begin
            (map-set seller-policies seller (unwrap! (as-max-len? (append current-policies policy-id) u100) (err u999)))
            (ok true)
        )
    )
)

(define-private (update-buyer-policies (buyer principal) (policy-id uint))
    (let ((current-policies (default-to (list) (map-get? buyer-policies buyer))))
        (begin
            (map-set buyer-policies buyer (unwrap! (as-max-len? (append current-policies policy-id) u100) (err u999)))
            (ok true)
        )
    )
)

(define-private (update-buyer-stats (buyer principal) (coverage-amount uint) (increment bool))
    (let ((current-stats (default-to {
            total-policies: u0,
            active-policies: u0,
            total-coverage: u0,
            risk-score: u50
        } (map-get? buyer-stats buyer))))
        (begin
            (map-set buyer-stats buyer {
                total-policies: (if increment 
                    (+ (get total-policies current-stats) u1)
                    (get total-policies current-stats)
                ),
                active-policies: (if increment
                    (+ (get active-policies current-stats) u1)
                    (- (get active-policies current-stats) u1)
                ),
                total-coverage: (if increment
                    (+ (get total-coverage current-stats) coverage-amount)
                    (- (get total-coverage current-stats) coverage-amount)
                ),
                risk-score: (get risk-score current-stats)
            })
            (ok true)
        )
    )
)

;; Public Functions

;; Create a new insurance policy
(define-public (create-policy (buyer principal) (coverage-amount uint) (policy-duration uint) (premium-amount uint) (invoice-reference (string-ascii 50)))
    (let (
        (policy-id (var-get next-policy-id))
        (current-block-height stacks-block-height)
        (expires-at (+ current-block-height policy-duration))
        (buyer-current-stats (default-to {
            total-policies: u0,
            active-policies: u0,
            total-coverage: u0,
            risk-score: u50
        } (map-get? buyer-stats buyer)))
    )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) (err u109))
        (asserts! (is-valid-coverage-amount coverage-amount) ERR_INVALID_AMOUNT)
        (asserts! (is-valid-duration policy-duration) ERR_INVALID_DURATION)
        (asserts! (> premium-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (not (is-eq tx-sender buyer)) (err u110))
        (asserts! (< (get active-policies buyer-current-stats) MAX_BUYER_POLICIES) ERR_BUYER_LIMIT_EXCEEDED)
        
        ;; Create the policy
        (map-set policies policy-id {
            seller: tx-sender,
            buyer: buyer,
            coverage-amount: coverage-amount,
            premium-amount: premium-amount,
            policy-duration: policy-duration,
            created-at: current-block-height,
            expires-at: expires-at,
            status: STATUS_DRAFT,
            invoice-reference: invoice-reference,
            premium-paid: false
        })
        
        ;; Update tracking maps
        (unwrap! (update-seller-policies tx-sender policy-id) (err u998))
        (unwrap! (update-buyer-policies buyer policy-id) (err u997))
        
        ;; Update counters
        (var-set next-policy-id (+ policy-id u1))
        (var-set total-policies-created (+ (var-get total-policies-created) u1))
        
        (ok policy-id)
    )
)

;; Pay premium to activate policy
(define-public (pay-premium (policy-id uint))
    (let (
        (policy (unwrap! (map-get? policies policy-id) ERR_INVALID_POLICY))
        (premium-amount (get premium-amount policy))
        (platform-fee (calculate-platform-fee premium-amount))
    )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) (err u109))
        (asserts! (is-policy-owner policy-id) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status policy) STATUS_DRAFT) ERR_POLICY_NOT_ACTIVE)
        (asserts! (not (get premium-paid policy)) (err u111))
        
        ;; Transfer premium from seller
        (try! (stx-transfer? premium-amount tx-sender (as-contract tx-sender)))
        
        ;; Store premium in escrow
        (map-set premium-escrow policy-id {
            amount: premium-amount,
            paid-at: stacks-block-height,
            released: false
        })
        
        ;; Update policy status
        (map-set policies policy-id (merge policy {
            status: STATUS_ACTIVE,
            premium-paid: true
        }))
        
        ;; Update buyer stats
        (unwrap! (update-buyer-stats (get buyer policy) (get coverage-amount policy) true) (err u996))
        
        ;; Update totals
        (var-set total-premium-collected (+ (var-get total-premium-collected) premium-amount))
        
        (ok true)
    )
)

;; Cancel policy (only by seller, only if draft status)
(define-public (cancel-policy (policy-id uint))
    (let (
        (policy (unwrap! (map-get? policies policy-id) ERR_INVALID_POLICY))
    )
        ;; Validation checks
        (asserts! (not (var-get contract-paused)) (err u109))
        (asserts! (is-policy-owner policy-id) ERR_UNAUTHORIZED)
        (asserts! (is-eq (get status policy) STATUS_DRAFT) ERR_POLICY_NOT_ACTIVE)
        
        ;; Update policy status
        (map-set policies policy-id (merge policy {
            status: STATUS_CANCELLED
        }))
        
        (ok true)
    )
)

;; Update policy status (internal function for claims processor)
(define-public (update-policy-status (policy-id uint) (new-status uint))
    (let (
        (policy (unwrap! (map-get? policies policy-id) ERR_INVALID_POLICY))
    )
        ;; Only contract owner or claims processor can update status
        (asserts! (or (is-contract-owner) (is-eq tx-sender (as-contract tx-sender))) ERR_UNAUTHORIZED)
        
        ;; Update policy status
        (map-set policies policy-id (merge policy {
            status: new-status
        }))
        
        ;; If policy is being claimed, update buyer stats
        (if (is-eq new-status STATUS_CLAIMED)
            (begin
                (unwrap! (update-buyer-stats (get buyer policy) (get coverage-amount policy) false) (err u995))
                (ok true)
            )
            (ok true)
        )
    )
)

;; Read-only functions

;; Get policy information
(define-read-only (get-policy-info (policy-id uint))
    (map-get? policies policy-id)
)

;; Get policies by seller
(define-read-only (get-seller-policies (seller principal))
    (default-to (list) (map-get? seller-policies seller))
)

;; Get policies by buyer
(define-read-only (get-buyer-policies (buyer principal))
    (default-to (list) (map-get? buyer-policies buyer))
)

;; Get buyer statistics
(define-read-only (get-buyer-stats (buyer principal))
    (map-get? buyer-stats buyer)
)

;; Get premium escrow info
(define-read-only (get-premium-escrow (policy-id uint))
    (map-get? premium-escrow policy-id)
)

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-policies: (var-get total-policies-created),
        total-premium-collected: (var-get total-premium-collected),
        contract-paused: (var-get contract-paused),
        next-policy-id: (var-get next-policy-id)
    }
)

;; Check if policy is active and not expired
(define-read-only (is-policy-active (policy-id uint))
    (match (map-get? policies policy-id)
        policy (and 
            (is-eq (get status policy) STATUS_ACTIVE)
            (< stacks-block-height (get expires-at policy))
        )
        false
    )
)

;; Admin functions

;; Pause/unpause contract
(define-public (set-contract-paused (paused bool))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (var-set contract-paused paused)
        (ok true)
    )
)

;; Emergency withdraw (only owner)
(define-public (emergency-withdraw (amount uint))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (as-contract (stx-transfer? amount tx-sender CONTRACT_OWNER))
    )
)
