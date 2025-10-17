;; HomeVote Member Registry Contract
;; Manages HOA member registration, verification, and role management

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_MEMBER_NOT_FOUND (err u101))
(define-constant ERR_MEMBER_EXISTS (err u102))
(define-constant ERR_INVALID_ROLE (err u103))
(define-constant ERR_MEMBER_NOT_ACTIVE (err u104))
(define-constant ERR_INVALID_ADDRESS (err u105))

;; Member roles
(define-constant ROLE_BOARD_MEMBER u1)
(define-constant ROLE_RESIDENT u2)
(define-constant ROLE_INACTIVE u0)

;; Member status
(define-constant STATUS_PENDING u0)
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_SUSPENDED u2)
(define-constant STATUS_REMOVED u3)

;; Data structures
(define-map members
    principal
    {
        role: uint,
        status: uint,
        registration-block: uint,
        property-address: (string-ascii 200),
        contact-info: (string-ascii 100),
        voting-power: uint,
        votes-cast: uint
    }
)

(define-map property-owners
    (string-ascii 200)
    principal
)

(define-map board-members
    principal
    {
        position: (string-ascii 50),
        term-start: uint,
        term-end: uint
    }
)

;; Data variables
(define-data-var total-members uint u0)
(define-data-var active-members uint u0)
(define-data-var board-member-count uint u0)
(define-data-var registration-fee uint u1000000) ;; 1 STX in microSTX

;; Read-only functions

;; Get member information
(define-read-only (get-member (member principal))
    (map-get? members member)
)

;; Check if member is active
(define-read-only (is-member-active (member principal))
    (match (map-get? members member)
        member-data (is-eq (get status member-data) STATUS_ACTIVE)
        false
    )
)

;; Check if member is board member
(define-read-only (is-board-member (member principal))
    (match (map-get? members member)
        member-data (is-eq (get role member-data) ROLE_BOARD_MEMBER)
        false
    )
)

;; Check if member can vote
(define-read-only (can-vote (member principal))
    (match (map-get? members member)
        member-data 
        (and 
            (is-eq (get status member-data) STATUS_ACTIVE)
            (or 
                (is-eq (get role member-data) ROLE_BOARD_MEMBER)
                (is-eq (get role member-data) ROLE_RESIDENT)
            )
        )
        false
    )
)

;; Get property owner
(define-read-only (get-property-owner (property-address (string-ascii 200)))
    (map-get? property-owners property-address)
)

;; Get board member info
(define-read-only (get-board-member-info (member principal))
    (map-get? board-members member)
)

;; Get total members
(define-read-only (get-total-members)
    (var-get total-members)
)

;; Get active members count
(define-read-only (get-active-members-count)
    (var-get active-members)
)

;; Get board member count
(define-read-only (get-board-member-count)
    (var-get board-member-count)
)

;; Get registration fee
(define-read-only (get-registration-fee)
    (var-get registration-fee)
)

;; Get member voting power
(define-read-only (get-voting-power (member principal))
    (match (map-get? members member)
        member-data (get voting-power member-data)
        u0
    )
)

;; Get member votes cast count
(define-read-only (get-votes-cast (member principal))
    (match (map-get? members member)
        member-data (get votes-cast member-data)
        u0
    )
)

;; Public functions

;; Register new member
(define-public (register-member 
    (member principal) 
    (property-address (string-ascii 200))
    (contact-info (string-ascii 100))
    (role uint)
)
    (begin
        ;; Validate inputs
        (asserts! (not (is-eq member tx-sender)) ERR_INVALID_ADDRESS)
        (asserts! (or (is-eq role ROLE_BOARD_MEMBER) (is-eq role ROLE_RESIDENT)) ERR_INVALID_ROLE)
        (asserts! (is-none (map-get? members member)) ERR_MEMBER_EXISTS)
        (asserts! (is-none (map-get? property-owners property-address)) ERR_MEMBER_EXISTS)
        
        ;; Only contract owner or board members can register new members
        (asserts! (or 
            (is-eq tx-sender CONTRACT_OWNER)
            (is-board-member tx-sender)
        ) ERR_UNAUTHORIZED)
        
        ;; Create member record
        (map-set members member {
            role: role,
            status: STATUS_PENDING,
            registration-block: stacks-block-height,
            property-address: property-address,
            contact-info: contact-info,
            voting-power: u1,
            votes-cast: u0
        })
        
        ;; Map property to owner
        (map-set property-owners property-address member)
        
        ;; Update counters
        (var-set total-members (+ (var-get total-members) u1))
        
        ;; If board member, add to board members map
        (if (is-eq role ROLE_BOARD_MEMBER)
            (begin
                (map-set board-members member {
                    position: "Board Member",
                    term-start: stacks-block-height,
                    term-end: (+ stacks-block-height u52560) ;; ~1 year in blocks
                })
                (var-set board-member-count (+ (var-get board-member-count) u1))
            )
            true
        )
        
        (ok member)
    )
)

;; Activate member (approve registration)
(define-public (activate-member (member principal))
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
        ;; Only contract owner or board members can activate
        (asserts! (or 
            (is-eq tx-sender CONTRACT_OWNER)
            (is-board-member tx-sender)
        ) ERR_UNAUTHORIZED)
        
        ;; Member must be pending
        (asserts! (is-eq (get status member-data) STATUS_PENDING) ERR_UNAUTHORIZED)
        
        ;; Update member status
        (map-set members member (merge member-data {
            status: STATUS_ACTIVE
        }))
        
        ;; Update active members count
        (var-set active-members (+ (var-get active-members) u1))
        
        (ok true)
    )
)

;; Suspend member
(define-public (suspend-member (member principal))
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
        ;; Only contract owner or board members can suspend
        (asserts! (or 
            (is-eq tx-sender CONTRACT_OWNER)
            (is-board-member tx-sender)
        ) ERR_UNAUTHORIZED)
        
        ;; Member must be active
        (asserts! (is-eq (get status member-data) STATUS_ACTIVE) ERR_MEMBER_NOT_ACTIVE)
        
        ;; Update member status
        (map-set members member (merge member-data {
            status: STATUS_SUSPENDED
        }))
        
        ;; Update active members count
        (var-set active-members (- (var-get active-members) u1))
        
        (ok true)
    )
)

;; Reactivate suspended member
(define-public (reactivate-member (member principal))
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
        ;; Only contract owner or board members can reactivate
        (asserts! (or 
            (is-eq tx-sender CONTRACT_OWNER)
            (is-board-member tx-sender)
        ) ERR_UNAUTHORIZED)
        
        ;; Member must be suspended
        (asserts! (is-eq (get status member-data) STATUS_SUSPENDED) ERR_UNAUTHORIZED)
        
        ;; Update member status
        (map-set members member (merge member-data {
            status: STATUS_ACTIVE
        }))
        
        ;; Update active members count
        (var-set active-members (+ (var-get active-members) u1))
        
        (ok true)
    )
)

;; Update member contact info
(define-public (update-contact-info (contact-info (string-ascii 100)))
    (let ((member-data (unwrap! (map-get? members tx-sender) ERR_MEMBER_NOT_FOUND)))
        ;; Update contact info
        (map-set members tx-sender (merge member-data {
            contact-info: contact-info
        }))
        
        (ok true)
    )
)

;; Increment votes cast counter
(define-public (increment-votes-cast (member principal))
    (let ((member-data (unwrap! (map-get? members member) ERR_MEMBER_NOT_FOUND)))
        ;; Only active members can have votes incremented
        (asserts! (is-eq (get status member-data) STATUS_ACTIVE) ERR_MEMBER_NOT_ACTIVE)
        
        ;; Update votes cast count
        (map-set members member (merge member-data {
            votes-cast: (+ (get votes-cast member-data) u1)
        }))
        
        (ok true)
    )
)

;; Update registration fee (board members only)
(define-public (update-registration-fee (new-fee uint))
    (begin
        ;; Only board members can update fee
        (asserts! (is-board-member tx-sender) ERR_UNAUTHORIZED)
        
        ;; Update fee
        (var-set registration-fee new-fee)
        
        (ok new-fee)
    )
)

;; Transfer property ownership
(define-public (transfer-property 
    (property-address (string-ascii 200))
    (new-owner principal)
    (contact-info (string-ascii 100))
)
    (let 
        (
            (current-owner (unwrap! (map-get? property-owners property-address) ERR_MEMBER_NOT_FOUND))
            (current-member-data (unwrap! (map-get? members current-owner) ERR_MEMBER_NOT_FOUND))
        )
        ;; Only current property owner or board member can transfer
        (asserts! (or 
            (is-eq tx-sender current-owner)
            (is-board-member tx-sender)
        ) ERR_UNAUTHORIZED)
        
        ;; New owner must not already be a member
        (asserts! (is-none (map-get? members new-owner)) ERR_MEMBER_EXISTS)
        
        ;; Register new owner as member
        (map-set members new-owner {
            role: ROLE_RESIDENT,
            status: STATUS_ACTIVE,
            registration-block: stacks-block-height,
            property-address: property-address,
            contact-info: contact-info,
            voting-power: u1,
            votes-cast: u0
        })
        
        ;; Update property ownership
        (map-set property-owners property-address new-owner)
        
        ;; Remove old owner
        (map-delete members current-owner)
        
        (ok new-owner)
    )
)

;; title: member-registry
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

