;; title: eco-lending
;; version: 1.0.0
;; summary: A lending and borrowing platform for carbon credits with collateral management
;; description: This contract enables users to lend carbon credits and borrow them by providing STX collateral

;; constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-insufficient-balance (err u102))
(define-constant err-insufficient-collateral (err u103))
(define-constant err-already-exists (err u104))
(define-constant err-loan-not-active (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-invalid-amount (err u107))
(define-constant err-loan-not-defaulted (err u108))

;; Collateral ratio: 150% (borrower must provide 1.5 STX per carbon credit borrowed)
(define-constant collateral-ratio u150)
(define-constant ratio-base u100)

;; data vars
(define-data-var next-loan-id uint u1)
(define-data-var platform-fee-rate uint u2) ;; 2% platform fee
(define-data-var total-carbon-credits-pooled uint u0)

;; data maps
;; Track carbon credit deposits by lenders
(define-map lender-deposits
  principal
  { amount: uint }
)

;; Track active loans
(define-map loans
  uint ;; loan-id
  {
    borrower: principal,
    lender: principal,
    carbon-credits-borrowed: uint,
    collateral-amount: uint,
    interest-rate: uint, ;; basis points (e.g., 500 = 5%)
    start-block: uint,
    duration-blocks: uint,
    is-active: bool,
    is-repaid: bool
  }
)

;; Track user loan IDs
(define-map user-loans
  principal
  (list 100 uint)
)

;; Track total stats
(define-map user-stats
  principal
  {
    total-lent: uint,
    total-borrowed: uint,
    active-loans: uint
  }
)

;; public functions

;; Lenders deposit carbon credits into the pool
(define-public (deposit-carbon-credits (amount uint))
  (let
    (
      (current-deposit (default-to { amount: u0 } (map-get? lender-deposits tx-sender)))
    )
    (asserts! (> amount u0) err-invalid-amount)

    ;; Update lender's deposit
    (map-set lender-deposits
      tx-sender
      { amount: (+ (get amount current-deposit) amount) }
    )

    ;; Update total pool
    (var-set total-carbon-credits-pooled (+ (var-get total-carbon-credits-pooled) amount))

    ;; Update stats
    (update-lender-stats tx-sender amount)

    (ok amount)
  )
)

;; Lenders withdraw carbon credits from the pool
(define-public (withdraw-carbon-credits (amount uint))
  (let
    (
      (current-deposit (unwrap! (map-get? lender-deposits tx-sender) err-not-found))
      (current-amount (get amount current-deposit))
    )
    (asserts! (>= current-amount amount) err-insufficient-balance)
    (asserts! (> amount u0) err-invalid-amount)

    ;; Update lender's deposit
    (if (is-eq current-amount amount)
      (map-delete lender-deposits tx-sender)
      (map-set lender-deposits
        tx-sender
        { amount: (- current-amount amount) }
      )
    )

    ;; Update total pool
    (var-set total-carbon-credits-pooled (- (var-get total-carbon-credits-pooled) amount))

    (ok amount)
  )
)

;; Borrowers request a loan by providing STX collateral
(define-public (request-loan (carbon-credits uint) (interest-rate uint) (duration-blocks uint))
  (let
    (
      (loan-id (var-get next-loan-id))
      (required-collateral (calculate-required-collateral carbon-credits))
      (lender (select-lender carbon-credits))
    )
    (asserts! (> carbon-credits u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-amount)
    (asserts! (<= (var-get total-carbon-credits-pooled) carbon-credits) err-insufficient-balance)

    ;; Transfer collateral from borrower to contract
    (try! (stx-transfer? required-collateral tx-sender (as-contract tx-sender)))

    ;; Create loan record
    (map-set loans
      loan-id
      {
        borrower: tx-sender,
        lender: lender,
        carbon-credits-borrowed: carbon-credits,
        collateral-amount: required-collateral,
        interest-rate: interest-rate,
        start-block: stacks-block-height,
        duration-blocks: duration-blocks,
        is-active: true,
        is-repaid: false
      }
    )

    ;; Update lender's available credits
    (deduct-from-lender lender carbon-credits)

    ;; Track user loans
    (add-user-loan tx-sender loan-id)

    ;; Update borrower stats
    (update-borrower-stats tx-sender carbon-credits)

    ;; Increment loan ID
    (var-set next-loan-id (+ loan-id u1))

    (ok loan-id)
  )
)

;; Borrowers repay their loan
(define-public (repay-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (borrower (get borrower loan))
      (lender (get lender loan))
      (carbon-credits (get carbon-credits-borrowed loan))
      (collateral (get collateral-amount loan))
      (interest (calculate-interest loan))
      (platform-fee (calculate-platform-fee interest))
      (lender-payment (- interest platform-fee))
    )
    (asserts! (is-eq tx-sender borrower) err-unauthorized)
    (asserts! (get is-active loan) err-loan-not-active)

    ;; Return carbon credits to lender's pool
    (try! (deposit-carbon-credits carbon-credits))

    ;; Return collateral to borrower
    (try! (as-contract (stx-transfer? collateral tx-sender borrower)))

    ;; Pay interest to lender (minus platform fee)
    (if (> lender-payment u0)
      (try! (stx-transfer? lender-payment borrower lender))
      true
    )

    ;; Pay platform fee to contract owner
    (if (> platform-fee u0)
      (try! (stx-transfer? platform-fee borrower contract-owner))
      true
    )

    ;; Update loan status
    (map-set loans
      loan-id
      (merge loan { is-active: false, is-repaid: true })
    )

    ;; Update borrower stats
    (decrement-active-loans tx-sender)

    (ok true)
  )
)

;; Lenders can liquidate defaulted loans
(define-public (liquidate-loan (loan-id uint))
  (let
    (
      (loan (unwrap! (map-get? loans loan-id) err-not-found))
      (lender (get lender loan))
      (collateral (get collateral-amount loan))
    )
    (asserts! (is-eq tx-sender lender) err-unauthorized)
    (asserts! (get is-active loan) err-loan-not-active)
    (asserts! (is-loan-defaulted loan) err-loan-not-defaulted)

    ;; Transfer collateral to lender
    (try! (as-contract (stx-transfer? collateral tx-sender lender)))

    ;; Update loan status
    (map-set loans
      loan-id
      (merge loan { is-active: false })
    )

    ;; Update borrower stats
    (decrement-active-loans (get borrower loan))

    (ok true)
  )
)

;; Owner can update platform fee
(define-public (set-platform-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= new-fee u10) err-invalid-amount) ;; Max 10% fee
    (var-set platform-fee-rate new-fee)
    (ok true)
  )
)

;; read only functions

;; Get lender deposit balance
(define-read-only (get-lender-deposit (lender principal))
  (ok (default-to { amount: u0 } (map-get? lender-deposits lender)))
)

;; Get loan details
(define-read-only (get-loan (loan-id uint))
  (ok (map-get? loans loan-id))
)

;; Get user stats
(define-read-only (get-user-stats (user principal))
  (ok (default-to
    { total-lent: u0, total-borrowed: u0, active-loans: u0 }
    (map-get? user-stats user)
  ))
)

;; Get total carbon credits in pool
(define-read-only (get-total-pool)
  (ok (var-get total-carbon-credits-pooled))
)

;; Get platform fee rate
(define-read-only (get-platform-fee-rate)
  (ok (var-get platform-fee-rate))
)

;; Calculate required collateral for a loan amount
(define-read-only (calculate-required-collateral (carbon-credits uint))
  (/ (* carbon-credits collateral-ratio) ratio-base)
)

;; Check if loan is defaulted
(define-read-only (is-loan-defaulted (loan {
    borrower: principal,
    lender: principal,
    carbon-credits-borrowed: uint,
    collateral-amount: uint,
    interest-rate: uint,
    start-block: uint,
    duration-blocks: uint,
    is-active: bool,
    is-repaid: bool
  }))
  (> stacks-block-height (+ (get start-block loan) (get duration-blocks loan)))
)

;; Get user's loan IDs
(define-read-only (get-user-loans (user principal))
  (ok (default-to (list) (map-get? user-loans user)))
)

;; private functions

;; Select a lender with sufficient credits (simplified - uses first available lender)
(define-private (select-lender (amount uint))
  contract-owner ;; Simplified: in production, implement pool-based lending
)

;; Deduct credits from lender
(define-private (deduct-from-lender (lender principal) (amount uint))
  (let
    (
      (current-deposit (unwrap-panic (map-get? lender-deposits lender)))
      (current-amount (get amount current-deposit))
    )
    (map-set lender-deposits
      lender
      { amount: (- current-amount amount) }
    )
    (var-set total-carbon-credits-pooled (- (var-get total-carbon-credits-pooled) amount))
  )
)

;; Calculate interest on a loan
(define-private (calculate-interest (loan {
    borrower: principal,
    lender: principal,
    carbon-credits-borrowed: uint,
    collateral-amount: uint,
    interest-rate: uint,
    start-block: uint,
    duration-blocks: uint,
    is-active: bool,
    is-repaid: bool
  }))
  (let
    (
      (principal-amount (get carbon-credits-borrowed loan))
      (rate (get interest-rate loan))
    )
    (/ (* principal-amount rate) u10000) ;; basis points calculation
  )
)

;; Calculate platform fee
(define-private (calculate-platform-fee (interest uint))
  (/ (* interest (var-get platform-fee-rate)) u100)
)

;; Update lender statistics
(define-private (update-lender-stats (lender principal) (amount uint))
  (let
    (
      (current-stats (default-to
        { total-lent: u0, total-borrowed: u0, active-loans: u0 }
        (map-get? user-stats lender)
      ))
    )
    (map-set user-stats
      lender
      (merge current-stats { total-lent: (+ (get total-lent current-stats) amount) })
    )
  )
)

;; Update borrower statistics
(define-private (update-borrower-stats (borrower principal) (amount uint))
  (let
    (
      (current-stats (default-to
        { total-lent: u0, total-borrowed: u0, active-loans: u0 }
        (map-get? user-stats borrower)
      ))
    )
    (map-set user-stats
      borrower
      (merge current-stats {
        total-borrowed: (+ (get total-borrowed current-stats) amount),
        active-loans: (+ (get active-loans current-stats) u1)
      })
    )
  )
)

;; Decrement active loans count
(define-private (decrement-active-loans (user principal))
  (let
    (
      (current-stats (unwrap-panic (map-get? user-stats user)))
    )
    (map-set user-stats
      user
      (merge current-stats { active-loans: (- (get active-loans current-stats) u1) })
    )
  )
)

;; Add loan to user's loan list
(define-private (add-user-loan (user principal) (loan-id uint))
  (let
    (
      (current-loans (default-to (list) (map-get? user-loans user)))
    )
    (map-set user-loans
      user
      (unwrap-panic (as-max-len? (append current-loans loan-id) u100))
    )
  )
)
