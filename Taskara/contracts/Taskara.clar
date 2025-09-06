;; Taskara Smart Contract
;; A contract for managing freelance gig payments between clients and freelancers

;; Constants
(define-constant contract-admin tx-sender)
(define-constant err-admin-only (err u200))
(define-constant err-gig-not-found (err u201))
(define-constant err-access-denied (err u202))
(define-constant err-invalid-rate (err u203))
(define-constant err-low-funds (err u204))
(define-constant err-duplicate-entry (err u205))
(define-constant err-invalid-duration (err u206))
(define-constant err-transaction-failed (err u207))

;; Data Variables
(define-data-var platform-operational bool true)

;; Data Maps
(define-map freelancers
    { freelancer: principal }
    {
        client: principal,
        project-rate: uint,
        total-hours-completed: uint,
        total-payments-received: uint,
        last-payout-block: uint,
        available: bool
    }
)

(define-map gig-sessions
    { freelancer: principal, gig-id: uint }
    {
        start-timestamp: uint,
        end-timestamp: uint,
        duration-hours: uint,
        payment-due: uint,
        completed: bool
    }
)

(define-map client-wallets
    { client: principal }
    { funds: uint }
)

(define-map freelancer-gig-tracker
    { freelancer: principal }
    { gig-count: uint }
)

;; Private Functions
(define-private (get-gig-count (freelancer principal))
    (default-to u0 (get gig-count (map-get? freelancer-gig-tracker { freelancer: freelancer })))
)

(define-private (increment-gig-count (freelancer principal))
    (let ((current-count (get-gig-count freelancer)))
        (map-set freelancer-gig-tracker 
            { freelancer: freelancer } 
            { gig-count: (+ current-count u1) }
        )
        (+ current-count u1)
    )
)

;; Read-only Functions
(define-read-only (get-freelancer-profile (freelancer principal))
    (map-get? freelancers { freelancer: freelancer })
)

(define-read-only (get-gig-details (freelancer principal) (gig-id uint))
    (map-get? gig-sessions { freelancer: freelancer, gig-id: gig-id })
)

(define-read-only (get-client-funds (client principal))
    (default-to u0 (get funds (map-get? client-wallets { client: client })))
)

(define-read-only (is-platform-operational)
    (var-get platform-operational)
)

(define-read-only (calculate-gig-payment (project-rate uint) (duration uint))
    (* project-rate duration)
)

;; Public Functions

;; Onboard a new freelancer
(define-public (onboard-freelancer (freelancer principal) (project-rate uint))
    (let ((client tx-sender))
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (> project-rate u0) err-invalid-rate)
        (asserts! (is-none (map-get? freelancers { freelancer: freelancer })) err-duplicate-entry)
        
        (map-set freelancers
            { freelancer: freelancer }
            {
                client: client,
                project-rate: project-rate,
                total-hours-completed: u0,
                total-payments-received: u0,
                last-payout-block: stacks-block-height,
                available: true
            }
        )
        (ok true)
    )
)

;; Adjust freelancer project rate (client only)
(define-public (adjust-project-rate (freelancer principal) (updated-rate uint))
    (let ((freelancer-profile (unwrap! (map-get? freelancers { freelancer: freelancer }) err-gig-not-found)))
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (is-eq tx-sender (get client freelancer-profile)) err-access-denied)
        (asserts! (> updated-rate u0) err-invalid-rate)
        
        (map-set freelancers
            { freelancer: freelancer }
            (merge freelancer-profile { project-rate: updated-rate })
        )
        (ok true)
    )
)

;; Submit completed gig hours
(define-public (submit-gig-hours (duration uint))
    (let (
        (freelancer tx-sender)
        (freelancer-profile (unwrap! (map-get? freelancers { freelancer: freelancer }) err-gig-not-found))
        (gig-id (increment-gig-count freelancer))
        (payment-due (calculate-gig-payment (get project-rate freelancer-profile) duration))
    )
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (get available freelancer-profile) err-access-denied)
        (asserts! (> duration u0) err-invalid-duration)
        
        ;; Create gig session
        (map-set gig-sessions
            { freelancer: freelancer, gig-id: gig-id }
            {
                start-timestamp: stacks-block-height,
                end-timestamp: stacks-block-height,
                duration-hours: duration,
                payment-due: payment-due,
                completed: false
            }
        )
        
        ;; Update freelancer totals
        (map-set freelancers
            { freelancer: freelancer }
            (merge freelancer-profile {
                total-hours-completed: (+ (get total-hours-completed freelancer-profile) duration)
            })
        )
        
        (ok gig-id)
    )
)

;; Add funds to client wallet
(define-public (add-client-funds (amount uint))
    (let ((client tx-sender))
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (> amount u0) err-invalid-rate)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Update client funds
        (let ((current-funds (get-client-funds client)))
            (map-set client-wallets
                { client: client }
                { funds: (+ current-funds amount) }
            )
        )
        (ok true)
    )
)

;; Process freelancer payment for specific gig
(define-public (process-payment (freelancer principal) (gig-id uint))
    (let (
        (client tx-sender)
        (freelancer-profile (unwrap! (map-get? freelancers { freelancer: freelancer }) err-gig-not-found))
        (gig-details (unwrap! (map-get? gig-sessions { freelancer: freelancer, gig-id: gig-id }) err-gig-not-found))
        (client-funds (get-client-funds client))
        (payment-amount (get payment-due gig-details))
    )
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (is-eq client (get client freelancer-profile)) err-access-denied)
        (asserts! (not (get completed gig-details)) err-duplicate-entry)
        (asserts! (>= client-funds payment-amount) err-low-funds)
        
        ;; Transfer payment to freelancer
        (try! (as-contract (stx-transfer? payment-amount tx-sender freelancer)))
        
        ;; Update client funds
        (map-set client-wallets
            { client: client }
            { funds: (- client-funds payment-amount) }
        )
        
        ;; Mark gig as completed
        (map-set gig-sessions
            { freelancer: freelancer, gig-id: gig-id }
            (merge gig-details { completed: true })
        )
        
        ;; Update freelancer payment history
        (map-set freelancers
            { freelancer: freelancer }
            (merge freelancer-profile {
                total-payments-received: (+ (get total-payments-received freelancer-profile) payment-amount),
                last-payout-block: stacks-block-height
            })
        )
        
        (ok true)
    )
)

;; Suspend freelancer (client only)
(define-public (suspend-freelancer (freelancer principal))
    (let ((freelancer-profile (unwrap! (map-get? freelancers { freelancer: freelancer }) err-gig-not-found)))
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (is-eq tx-sender (get client freelancer-profile)) err-access-denied)
        
        (map-set freelancers
            { freelancer: freelancer }
            (merge freelancer-profile { available: false })
        )
        (ok true)
    )
)

;; Reactivate freelancer (client only)
(define-public (reactivate-freelancer (freelancer principal))
    (let ((freelancer-profile (unwrap! (map-get? freelancers { freelancer: freelancer }) err-gig-not-found)))
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (is-eq tx-sender (get client freelancer-profile)) err-access-denied)
        
        (map-set freelancers
            { freelancer: freelancer }
            (merge freelancer-profile { available: true })
        )
        (ok true)
    )
)

;; Withdraw client funds (client only)
(define-public (withdraw-client-funds (amount uint))
    (let (
        (client tx-sender)
        (available-funds (get-client-funds client))
    )
        (asserts! (var-get platform-operational) err-gig-not-found)
        (asserts! (> amount u0) err-invalid-rate)
        (asserts! (>= available-funds amount) err-low-funds)
        
        ;; Transfer STX back to client
        (try! (as-contract (stx-transfer? amount tx-sender client)))
        
        ;; Update funds
        (map-set client-wallets
            { client: client }
            { funds: (- available-funds amount) }
        )
        (ok true)
    )
)

;; Emergency functions (contract admin only)
(define-public (halt-platform)
    (begin
        (asserts! (is-eq tx-sender contract-admin) err-admin-only)
        (var-set platform-operational false)
        (ok true)
    )
)

(define-public (restore-platform)
    (begin
        (asserts! (is-eq tx-sender contract-admin) err-admin-only)
        (var-set platform-operational true)
        (ok true)
    )
)