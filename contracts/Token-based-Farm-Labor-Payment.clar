(define-fungible-token farm-token)

(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_WORKER_NOT_FOUND (err u103))
(define-constant ERR_PAYMENT_ALREADY_RELEASED (err u104))
(define-constant ERR_RELEASE_TIME_NOT_REACHED (err u105))
(define-constant ERR_INVALID_WORKER (err u106))
(define-constant ERR_FARM_NOT_FOUND (err u107))
(define-constant ERR_ALREADY_REGISTERED (err u108))
(define-constant ERR_INVALID_DURATION (err u109))
(define-constant ERR_INSUFFICIENT_HISTORY (err u110))

(define-constant BLOCKS_PER_WEEK u1008)
(define-constant BLOCKS_PER_DAY u144)
(define-constant MIN_PAYMENT_AMOUNT u1000)
(define-constant MAX_WORKERS_PER_FARM u100)

(define-data-var total-farms uint u0)
(define-data-var total-workers uint u0)
(define-data-var total-payments uint u0)

(define-map farms
    { farm-id: uint }
    {
        owner: principal,
        name: (string-ascii 50),
        location: (string-ascii 100),
        active: bool,
        worker-count: uint,
        total-paid: uint,
        created-at: uint,
    }
)

(define-map workers
    { worker-id: principal }
    {
        name: (string-ascii 50),
        farm-id: uint,
        hourly-rate: uint,
        total-earned: uint,
        active: bool,
        registered-at: uint,
    }
)

(define-map payment-schedules
    { payment-id: uint }
    {
        worker: principal,
        farm-id: uint,
        amount: uint,
        locked-at: uint,
        release-at: uint,
        released: bool,
        work-hours: uint,
        week-number: uint,
    }
)

(define-map farm-balances
    { farm-id: uint }
    { balance: uint }
)

(define-map worker-weekly-earnings
    {
        worker: principal,
        week: uint,
    }
    {
        amount: uint,
        hours: uint,
    }
)

(define-map worker-performance-scores
    { worker: principal }
    {
        consistency-score: uint,
        total-weeks-worked: uint,
        on-time-releases: uint,
        total-releases: uint,
        average-hours-per-week: uint,
        last-updated: uint,
    }
)

(define-read-only (get-farm-info (farm-id uint))
    (map-get? farms { farm-id: farm-id })
)

(define-read-only (get-worker-info (worker principal))
    (map-get? workers { worker-id: worker })
)

(define-read-only (get-payment-info (payment-id uint))
    (map-get? payment-schedules { payment-id: payment-id })
)

(define-read-only (get-farm-balance (farm-id uint))
    (default-to u0 (get balance (map-get? farm-balances { farm-id: farm-id })))
)

(define-read-only (get-current-week)
    (/ (- stacks-block-height u1) BLOCKS_PER_WEEK)
)

(define-read-only (get-worker-weekly-stats
        (worker principal)
        (week uint)
    )
    (map-get? worker-weekly-earnings {
        worker: worker,
        week: week,
    })
)

(define-read-only (get-contract-stats)
    {
        total-farms: (var-get total-farms),
        total-workers: (var-get total-workers),
        total-payments: (var-get total-payments),
        current-week: (get-current-week),
    }
)

(define-read-only (calculate-weekly-payment
        (worker principal)
        (hours uint)
    )
    (match (get-worker-info worker)
        worker-data (ok (* hours (get hourly-rate worker-data)))
        ERR_WORKER_NOT_FOUND
    )
)

(define-read-only (is-payment-ready (payment-id uint))
    (match (get-payment-info payment-id)
        payment-data (and
            (not (get released payment-data))
            (>= stacks-block-height (get release-at payment-data))
        )
        false
    )
)

(define-read-only (get-worker-performance (worker principal))
    (map-get? worker-performance-scores { worker: worker })
)

(define-read-only (calculate-performance-rating (worker principal))
    (match (get-worker-performance worker)
        performance-data (let (
                (consistency (get consistency-score performance-data))
                (release-ratio (if (> (get total-releases performance-data) u0)
                    (/ (* (get on-time-releases performance-data) u100)
                        (get total-releases performance-data)
                    )
                    u0
                ))
                (activity-score (let ((weeks-score (* (get total-weeks-worked performance-data) u5)))
                    (if (< weeks-score u100)
                        weeks-score
                        u100
                    )
                ))
            )
            (ok (let ((final-score (/ (+ consistency release-ratio activity-score) u3)))
                (if (< final-score u100)
                    final-score
                    u100
                )
            ))
        )
        ERR_WORKER_NOT_FOUND
    )
)

(define-public (register-farm
        (name (string-ascii 50))
        (location (string-ascii 100))
    )
    (let (
            (farm-id (+ (var-get total-farms) u1))
            (current-height stacks-block-height)
        )
        (asserts! (> (len name) u0) ERR_INVALID_AMOUNT)
        (asserts! (> (len location) u0) ERR_INVALID_AMOUNT)

        (map-set farms { farm-id: farm-id } {
            owner: tx-sender,
            name: name,
            location: location,
            active: true,
            worker-count: u0,
            total-paid: u0,
            created-at: current-height,
        })

        (map-set farm-balances { farm-id: farm-id } { balance: u0 })
        (var-set total-farms farm-id)
        (ok farm-id)
    )
)

(define-public (register-worker
        (name (string-ascii 50))
        (farm-id uint)
        (hourly-rate uint)
    )
    (let (
            (farm-data (unwrap! (get-farm-info farm-id) ERR_FARM_NOT_FOUND))
            (current-height stacks-block-height)
        )
        (asserts! (> (len name) u0) ERR_INVALID_AMOUNT)
        (asserts! (> hourly-rate u0) ERR_INVALID_AMOUNT)
        (asserts! (get active farm-data) ERR_FARM_NOT_FOUND)
        (asserts! (< (get worker-count farm-data) MAX_WORKERS_PER_FARM)
            ERR_INVALID_WORKER
        )
        (asserts! (is-none (get-worker-info tx-sender)) ERR_ALREADY_REGISTERED)

        (map-set workers { worker-id: tx-sender } {
            name: name,
            farm-id: farm-id,
            hourly-rate: hourly-rate,
            total-earned: u0,
            active: true,
            registered-at: current-height,
        })

        (map-set worker-performance-scores { worker: tx-sender } {
            consistency-score: u50,
            total-weeks-worked: u0,
            on-time-releases: u0,
            total-releases: u0,
            average-hours-per-week: u0,
            last-updated: current-height,
        })

        (map-set farms { farm-id: farm-id }
            (merge farm-data { worker-count: (+ (get worker-count farm-data) u1) })
        )

        (var-set total-workers (+ (var-get total-workers) u1))
        (ok true)
    )
)

(define-public (fund-farm
        (farm-id uint)
        (amount uint)
    )
    (let (
            (farm-data (unwrap! (get-farm-info farm-id) ERR_FARM_NOT_FOUND))
            (current-balance (get-farm-balance farm-id))
        )
        (asserts! (is-eq tx-sender (get owner farm-data)) ERR_UNAUTHORIZED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        (try! (ft-mint? farm-token amount tx-sender))
        (map-set farm-balances { farm-id: farm-id } { balance: (+ current-balance amount) })
        (ok true)
    )
)

(define-public (schedule-payment
        (worker principal)
        (hours uint)
    )
    (let (
            (worker-data (unwrap! (get-worker-info worker) ERR_WORKER_NOT_FOUND))
            (farm-id (get farm-id worker-data))
            (farm-data (unwrap! (get-farm-info farm-id) ERR_FARM_NOT_FOUND))
            (payment-amount (* hours (get hourly-rate worker-data)))
            (current-balance (get-farm-balance farm-id))
            (payment-id (+ (var-get total-payments) u1))
            (current-height stacks-block-height)
            (release-height (+ current-height BLOCKS_PER_WEEK))
            (current-week (get-current-week))
        )
        (asserts! (is-eq tx-sender (get owner farm-data)) ERR_UNAUTHORIZED)
        (asserts! (> hours u0) ERR_INVALID_AMOUNT)
        (asserts! (>= payment-amount MIN_PAYMENT_AMOUNT) ERR_INVALID_AMOUNT)
        (asserts! (get active worker-data) ERR_WORKER_NOT_FOUND)
        (asserts! (>= current-balance payment-amount) ERR_INSUFFICIENT_BALANCE)

        (map-set payment-schedules { payment-id: payment-id } {
            worker: worker,
            farm-id: farm-id,
            amount: payment-amount,
            locked-at: current-height,
            release-at: release-height,
            released: false,
            work-hours: hours,
            week-number: current-week,
        })

        (map-set farm-balances { farm-id: farm-id } { balance: (- current-balance payment-amount) })

        (let ((existing-weekly (default-to {
                amount: u0,
                hours: u0,
            }
                (get-worker-weekly-stats worker current-week)
            )))
            (map-set worker-weekly-earnings {
                worker: worker,
                week: current-week,
            } {
                amount: (+ (get amount existing-weekly) payment-amount),
                hours: (+ (get hours existing-weekly) hours),
            })
        )

        (var-set total-payments payment-id)
        (ok payment-id)
    )
)

(define-public (release-payment (payment-id uint))
    (let (
            (payment-data (unwrap! (get-payment-info payment-id) ERR_INVALID_AMOUNT))
            (worker (get worker payment-data))
            (amount (get amount payment-data))
            (worker-data (unwrap! (get-worker-info worker) ERR_WORKER_NOT_FOUND))
            (farm-data (unwrap! (get-farm-info (get farm-id payment-data))
                ERR_FARM_NOT_FOUND
            ))
        )
        (asserts! (not (get released payment-data)) ERR_PAYMENT_ALREADY_RELEASED)
        (asserts! (>= stacks-block-height (get release-at payment-data))
            ERR_RELEASE_TIME_NOT_REACHED
        )
        (asserts!
            (or (is-eq tx-sender worker) (is-eq tx-sender (get owner farm-data)))
            ERR_UNAUTHORIZED
        )

        (try! (ft-transfer? farm-token amount tx-sender worker))

        (map-set payment-schedules { payment-id: payment-id }
            (merge payment-data { released: true })
        )

        (map-set workers { worker-id: worker }
            (merge worker-data { total-earned: (+ (get total-earned worker-data) amount) })
        )

        (map-set farms { farm-id: (get farm-id payment-data) }
            (merge farm-data { total-paid: (+ (get total-paid farm-data) amount) })
        )

        (try! (update-performance-on-release worker payment-data))
        (ok true)
    )
)

(define-public (update-worker-rate
        (worker principal)
        (new-rate uint)
    )
    (let (
            (worker-data (unwrap! (get-worker-info worker) ERR_WORKER_NOT_FOUND))
            (farm-data (unwrap! (get-farm-info (get farm-id worker-data)) ERR_FARM_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get owner farm-data)) ERR_UNAUTHORIZED)
        (asserts! (> new-rate u0) ERR_INVALID_AMOUNT)

        (map-set workers { worker-id: worker }
            (merge worker-data { hourly-rate: new-rate })
        )
        (ok true)
    )
)

(define-public (deactivate-worker (worker principal))
    (let (
            (worker-data (unwrap! (get-worker-info worker) ERR_WORKER_NOT_FOUND))
            (farm-data (unwrap! (get-farm-info (get farm-id worker-data)) ERR_FARM_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get owner farm-data)) ERR_UNAUTHORIZED)

        (map-set workers { worker-id: worker }
            (merge worker-data { active: false })
        )
        (ok true)
    )
)

(define-public (emergency-release (payment-id uint))
    (let (
            (payment-data (unwrap! (get-payment-info payment-id) ERR_INVALID_AMOUNT))
            (farm-data (unwrap! (get-farm-info (get farm-id payment-data))
                ERR_FARM_NOT_FOUND
            ))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (not (get released payment-data)) ERR_PAYMENT_ALREADY_RELEASED)

        (try! (release-payment payment-id))
        (ok true)
    )
)

(define-public (batch-release-payments (payment-ids (list 20 uint)))
    (let ((results (map release-single-payment payment-ids)))
        (ok results)
    )
)

(define-private (release-single-payment (payment-id uint))
    (if (is-payment-ready payment-id)
        (release-payment payment-id)
        (ok false)
    )
)

(define-private (update-performance-on-release
        (worker principal)
        (payment-data {
            worker: principal,
            farm-id: uint,
            amount: uint,
            locked-at: uint,
            release-at: uint,
            released: bool,
            work-hours: uint,
            week-number: uint,
        })
    )
    (let (
            (performance-data (unwrap! (get-worker-performance worker) ERR_WORKER_NOT_FOUND))
            (is-on-time (>= stacks-block-height (get release-at payment-data)))
            (new-total-releases (+ (get total-releases performance-data) u1))
            (new-on-time-releases (if is-on-time
                (+ (get on-time-releases performance-data) u1)
                (get on-time-releases performance-data)
            ))
            (new-total-weeks (+ (get total-weeks-worked performance-data) u1))
            (new-consistency (if (and (> new-total-weeks u4) is-on-time)
                (let ((score-increase (+ (get consistency-score performance-data) u5)))
                    (if (< score-increase u100)
                        score-increase
                        u100
                    )
                )
                (if (and (> new-total-weeks u4) (not is-on-time))
                    (let ((current-score (get consistency-score performance-data)))
                        (if (> current-score u3)
                            (- current-score u3)
                            u0
                        )
                    )
                    (get consistency-score performance-data)
                )
            ))
        )
        (map-set worker-performance-scores { worker: worker } {
            consistency-score: new-consistency,
            total-weeks-worked: new-total-weeks,
            on-time-releases: new-on-time-releases,
            total-releases: new-total-releases,
            average-hours-per-week: (/
                (+
                    (* (get average-hours-per-week performance-data)
                        (- new-total-weeks u1)
                    )
                    (get work-hours payment-data)
                )
                new-total-weeks
            ),
            last-updated: stacks-block-height,
        })
        (ok true)
    )
)

(define-public (get-worker-performance-summary (worker principal))
    (match (get-worker-performance worker)
        performance-data (let ((rating-result (unwrap! (calculate-performance-rating worker) ERR_WORKER_NOT_FOUND)))
            (ok {
                performance-rating: rating-result,
                consistency-score: (get consistency-score performance-data),
                total-weeks-worked: (get total-weeks-worked performance-data),
                release-success-rate: (if (> (get total-releases performance-data) u0)
                    (/ (* (get on-time-releases performance-data) u100)
                        (get total-releases performance-data)
                    )
                    u0
                ),
                average-hours: (get average-hours-per-week performance-data),
            })
        )
        ERR_WORKER_NOT_FOUND
    )
)
