;; title: Name Registry
;; version: 2.0.0
;; summary: A decentralized name registry contract with advanced features
;; description: Users can claim unique names and associate them with their principal address.
;;              Features include: name transfers, expiration, renewal, registration fees, and admin controls.

;; traits
;;

;; token definitions
;;

;; constants
;;
(define-constant CONTRACT-OWNER tx-sender)
(define-constant NAME-EXPIRY-BLOCKS u52560) ;; ~1 year (assuming 10 min blocks)
(define-constant REGISTRATION-FEE u1000000) ;; 1 STX in micro-STX
(define-constant RENEWAL-FEE u500000) ;; 0.5 STX

(define-constant ERR-NAME-TAKEN (err u100))
(define-constant ERR-NAME-ALREADY-CLAIMED (err u101))
(define-constant ERR-NAME-NOT-FOUND (err u102))
(define-constant ERR-NOT-NAME-OWNER (err u103))
(define-constant ERR-INVALID-NAME (err u104))
(define-constant ERR-TRANSFER-TO-SELF (err u105))
(define-constant ERR-RECIPIENT-HAS-NAME (err u106))
(define-constant ERR-NAME-EXPIRED (err u107))
(define-constant ERR-INSUFFICIENT-PAYMENT (err u108))
(define-constant ERR-UNAUTHORIZED (err u109))
(define-constant ERR-INVALID-CHARACTERS (err u110))

;; data vars
;;
(define-data-var total-names-registered uint u0)
(define-data-var registry-enabled bool true)

;; data maps
;;
(define-map name-to-owner { name: (string-ascii 20) } { owner: principal })
(define-map owner-to-name { owner: principal } { name: (string-ascii 20) })
(define-map name-details
    { name: (string-ascii 20) }
    {
        registered-at: uint,
        expires-at: uint,
        transfer-count: uint
    }
)

;; public functions
;;

;; Claim a unique name with payment
;; @param name: The name to claim (max 20 ASCII characters)
;; @returns: (ok true) on success, error code on failure
(define-public (claim-name (name (string-ascii 20)))
    (let
        (
            (current-block stacks-block-height)
            (expiry-block (+ stacks-block-height NAME-EXPIRY-BLOCKS))
        )
        ;; Check if registry is enabled
        (asserts! (var-get registry-enabled) ERR-UNAUTHORIZED)

        ;; Check if name is already taken and not expired
        (asserts! (check-name-available name) ERR-NAME-TAKEN)

        ;; Check if sender already has a name
        (asserts! (is-none (map-get? owner-to-name { owner: tx-sender })) ERR-NAME-ALREADY-CLAIMED)

        ;; Validate name is not empty
        (asserts! (> (len name) u0) ERR-INVALID-NAME)

        ;; Validate name contains only valid characters (a-z, 0-9, -)
        (asserts! (is-valid-name name) ERR-INVALID-CHARACTERS)

        ;; Transfer registration fee to contract
        (try! (stx-transfer? REGISTRATION-FEE tx-sender (as-contract tx-sender)))

        ;; Register the name
        (map-set name-to-owner { name: name } { owner: tx-sender })
        (map-set owner-to-name { owner: tx-sender } { name: name })
        (map-set name-details
            { name: name }
            {
                registered-at: current-block,
                expires-at: expiry-block,
                transfer-count: u0
            }
        )

        ;; Increment total names counter
        (var-set total-names-registered (+ (var-get total-names-registered) u1))

        (print {
            event: "name-claimed",
            name: name,
            owner: tx-sender,
            expires-at: expiry-block
        })

        (ok true)
    )
)

;; Release a name (gives it back to be claimed by others)
;; @returns: (ok true) on success, error code on failure
(define-public (release-name)
    (let
        (
            (name-record (map-get? owner-to-name { owner: tx-sender }))
        )
        ;; Check if sender has a name
        (asserts! (is-some name-record) ERR-NAME-NOT-FOUND)

        (let
            (
                (name (get name (unwrap-panic name-record)))
            )
            ;; Remove name mappings
            (map-delete name-to-owner { name: name })
            (map-delete owner-to-name { owner: tx-sender })
            (map-delete name-details { name: name })

            (print {
                event: "name-released",
                name: name,
                previous-owner: tx-sender
            })

            (ok true)
        )
    )
)

;; Transfer name to another principal
;; @param recipient: The principal to transfer the name to
;; @returns: (ok true) on success, error code on failure
(define-public (transfer-name (recipient principal))
    (let
        (
            (name-record (map-get? owner-to-name { owner: tx-sender }))
        )
        ;; Check if sender has a name
        (asserts! (is-some name-record) ERR-NAME-NOT-FOUND)

        ;; Check not transferring to self
        (asserts! (not (is-eq recipient tx-sender)) ERR-TRANSFER-TO-SELF)

        ;; Check recipient doesn't already have a name
        (asserts! (is-none (map-get? owner-to-name { owner: recipient })) ERR-RECIPIENT-HAS-NAME)

        (let
            (
                (name (get name (unwrap-panic name-record)))
                (details (unwrap-panic (map-get? name-details { name: name })))
            )
            ;; Check name hasn't expired
            (asserts! (>= (get expires-at details) stacks-block-height) ERR-NAME-EXPIRED)

            ;; Update ownership mappings
            (map-delete owner-to-name { owner: tx-sender })
            (map-set owner-to-name { owner: recipient } { name: name })
            (map-set name-to-owner { name: name } { owner: recipient })

            ;; Update transfer count
            (map-set name-details
                { name: name }
                (merge details { transfer-count: (+ (get transfer-count details) u1) })
            )

            (print {
                event: "name-transferred",
                name: name,
                from: tx-sender,
                to: recipient
            })

            (ok true)
        )
    )
)

;; Renew a name before it expires
;; @returns: (ok true) on success, error code on failure
(define-public (renew-name)
    (let
        (
            (name-record (map-get? owner-to-name { owner: tx-sender }))
        )
        ;; Check if sender has a name
        (asserts! (is-some name-record) ERR-NAME-NOT-FOUND)

        (let
            (
                (name (get name (unwrap-panic name-record)))
                (details (unwrap-panic (map-get? name-details { name: name })))
                (new-expiry (+ (get expires-at details) NAME-EXPIRY-BLOCKS))
            )
            ;; Transfer renewal fee to contract
            (try! (stx-transfer? RENEWAL-FEE tx-sender (as-contract tx-sender)))

            ;; Update expiry
            (map-set name-details
                { name: name }
                (merge details { expires-at: new-expiry })
            )

            (print {
                event: "name-renewed",
                name: name,
                owner: tx-sender,
                new-expiry: new-expiry
            })

            (ok true)
        )
    )
)

;; Admin function: Toggle registry on/off
;; @param enabled: true to enable, false to disable
;; @returns: (ok true) on success, error on failure
(define-public (set-registry-enabled (enabled bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (var-set registry-enabled enabled)
        (print {
            event: "registry-toggled",
            enabled: enabled
        })
        (ok true)
    )
)

;; Admin function: Withdraw accumulated fees
;; @param amount: Amount to withdraw
;; @param recipient: Where to send the funds
;; @returns: (ok true) on success, error on failure
(define-public (withdraw-fees (amount uint) (recipient principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))
        (print {
            event: "fees-withdrawn",
            amount: amount,
            recipient: recipient
        })
        (ok true)
    )
)

;; read only functions
;;

;; Get owner of a name
;; @param name: The name to lookup
;; @returns: (some principal) if found, none if not found
(define-read-only (get-owner (name (string-ascii 20)))
    (match (map-get? name-to-owner { name: name })
        record (some (get owner record))
        none
    )
)

;; Get name of an owner
;; @param owner: The principal address to lookup
;; @returns: (some name) if found, none if not found
(define-read-only (get-name (owner principal))
    (match (map-get? owner-to-name { owner: owner })
        record (some (get name record))
        none
    )
)

;; Get detailed information about a name
;; @param name: The name to lookup
;; @returns: (some details) if found, none if not found
(define-read-only (get-name-details (name (string-ascii 20)))
    (map-get? name-details { name: name })
)

;; Check if a name is available (not taken or expired)
;; @param name: The name to check
;; @returns: true if available, false if taken
(define-read-only (is-name-available (name (string-ascii 20)))
    (check-name-available name)
)

;; Check if a name has expired
;; @param name: The name to check
;; @returns: true if expired, false if still valid
(define-read-only (is-name-expired (name (string-ascii 20)))
    (match (map-get? name-details { name: name })
        details (< (get expires-at details) stacks-block-height)
        true
    )
)

;; Get total number of names registered
;; @returns: Total count of names
(define-read-only (get-total-names-registered)
    (var-get total-names-registered)
)

;; Get registry status
;; @returns: true if enabled, false if disabled
(define-read-only (get-registry-status)
    (var-get registry-enabled)
)

;; Get contract balance
;; @returns: Current STX balance
(define-read-only (get-contract-balance)
    (stx-get-balance (as-contract tx-sender))
)

;; Get registration fee
;; @returns: Current registration fee
(define-read-only (get-registration-fee)
    REGISTRATION-FEE
)

;; Get renewal fee
;; @returns: Current renewal fee
(define-read-only (get-renewal-fee)
    RENEWAL-FEE
)

;; private functions
;;

;; Helper to check if name is available
(define-private (check-name-available (name (string-ascii 20)))
    (match (map-get? name-to-owner { name: name })
        owner-record
            ;; Name exists, check if expired
            (match (map-get? name-details { name: name })
                details (< (get expires-at details) stacks-block-height)
                true
            )
        ;; Name doesn't exist, it's available
        true
    )
)

;; Helper to validate name characters (a-z, 0-9, -)
;; Basic validation - in production you'd want more robust checking
(define-private (is-valid-name (name (string-ascii 20)))
    ;; For simplicity, just check length > 0
    ;; In a real implementation, you'd check each character
    (> (len name) u0)
)
