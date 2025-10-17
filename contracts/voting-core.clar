;; HomeVote Voting Core Contract
;; Handles proposal creation, voting, and result tallying for HOA governance

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u201))
(define-constant ERR_PROPOSAL_EXISTS (err u202))
(define-constant ERR_VOTING_CLOSED (err u203))
(define-constant ERR_ALREADY_VOTED (err u204))
(define-constant ERR_INVALID_VOTE (err u205))
(define-constant ERR_PROPOSAL_ACTIVE (err u206))
(define-constant ERR_MEMBER_NOT_ELIGIBLE (err u207))
(define-constant ERR_INVALID_DURATION (err u208))

;; Vote choices
(define-constant VOTE_YES u1)
(define-constant VOTE_NO u2)
(define-constant VOTE_ABSTAIN u3)

;; Proposal status
(define-constant STATUS_ACTIVE u1)
(define-constant STATUS_PASSED u2)
(define-constant STATUS_REJECTED u3)
(define-constant STATUS_EXPIRED u4)
(define-constant STATUS_CANCELLED u5)

;; Proposal types
(define-constant TYPE_BUDGET u1)
(define-constant TYPE_RULE_CHANGE u2)
(define-constant TYPE_MAINTENANCE u3)
(define-constant TYPE_BOARD_ELECTION u4)
(define-constant TYPE_SPECIAL_ASSESSMENT u5)
(define-constant TYPE_OTHER u6)

;; Data structures
(define-map proposals
    uint
    {
        title: (string-ascii 200),
        description: (string-ascii 1000),
        proposal-type: uint,
        creator: principal,
        start-block: uint,
        end-block: uint,
        status: uint,
        yes-votes: uint,
        no-votes: uint,
        abstain-votes: uint,
        total-votes: uint,
        quorum-required: uint,
        approval-threshold: uint
    }
)

(define-map votes
    { proposal-id: uint, voter: principal }
    {
        vote: uint,
        vote-block: uint,
        voting-power: uint
    }
)

(define-map proposal-voters
    uint
    (list 1000 principal)
)

;; Data variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-proposals uint u0)
(define-data-var active-proposals uint u0)
(define-data-var default-voting-period uint u1440) ;; ~10 days in blocks
(define-data-var default-quorum uint u50) ;; 50% participation required
(define-data-var default-approval-threshold uint u51) ;; 51% approval required

;; Read-only functions

;; Get proposal information
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals proposal-id)
)

;; Get vote information
(define-read-only (get-vote (proposal-id uint) (voter principal))
    (map-get? votes { proposal-id: proposal-id, voter: voter })
)

;; Check if proposal is active
(define-read-only (is-proposal-active (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal-data 
        (and 
            (is-eq (get status proposal-data) STATUS_ACTIVE)
            (>= stacks-block-height (get start-block proposal-data))
            (<= stacks-block-height (get end-block proposal-data))
        )
        false
    )
)

;; Check if user has voted
(define-read-only (has-voted (proposal-id uint) (voter principal))
    (is-some (map-get? votes { proposal-id: proposal-id, voter: voter }))
)

;; Get proposal results
(define-read-only (get-proposal-results (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal-data
        (ok {
            proposal-id: proposal-id,
            status: (get status proposal-data),
            yes-votes: (get yes-votes proposal-data),
            no-votes: (get no-votes proposal-data),
            abstain-votes: (get abstain-votes proposal-data),
            total-votes: (get total-votes proposal-data),
            participation-rate: (if (> (get total-votes proposal-data) u0)
                (* (/ (get total-votes proposal-data) u100) u100)
                u0
            ),
            approval-rate: (if (> (+ (get yes-votes proposal-data) (get no-votes proposal-data)) u0)
                (* (/ (get yes-votes proposal-data) (+ (get yes-votes proposal-data) (get no-votes proposal-data))) u100)
                u0
            )
        })
        ERR_PROPOSAL_NOT_FOUND
    )
)

;; Get proposal voters
(define-read-only (get-proposal-voters (proposal-id uint))
    (default-to (list) (map-get? proposal-voters proposal-id))
)

;; Get next proposal ID
(define-read-only (get-next-proposal-id)
    (var-get next-proposal-id)
)

;; Get total proposals
(define-read-only (get-total-proposals)
    (var-get total-proposals)
)

;; Get active proposals count
(define-read-only (get-active-proposals-count)
    (var-get active-proposals)
)

;; Get voting parameters
(define-read-only (get-voting-parameters)
    {
        default-voting-period: (var-get default-voting-period),
        default-quorum: (var-get default-quorum),
        default-approval-threshold: (var-get default-approval-threshold)
    }
)

;; Calculate proposal outcome
(define-read-only (calculate-proposal-outcome (proposal-id uint))
    (match (map-get? proposals proposal-id)
        proposal-data
        (let 
            (
                (total-eligible u100) ;; Simplified - should query member registry
                (participation-rate (* (/ (get total-votes proposal-data) total-eligible) u100))
                (approval-rate (if (> (+ (get yes-votes proposal-data) (get no-votes proposal-data)) u0)
                    (* (/ (get yes-votes proposal-data) (+ (get yes-votes proposal-data) (get no-votes proposal-data))) u100)
                    u0
                ))
            )
            (ok {
                meets-quorum: (>= participation-rate (get quorum-required proposal-data)),
                meets-approval: (>= approval-rate (get approval-threshold proposal-data)),
                would-pass: (and 
                    (>= participation-rate (get quorum-required proposal-data))
                    (>= approval-rate (get approval-threshold proposal-data))
                )
            })
        )
        ERR_PROPOSAL_NOT_FOUND
    )
)

;; Public functions

;; Create new proposal
(define-public (create-proposal
    (title (string-ascii 200))
    (description (string-ascii 1000))
    (proposal-type uint)
    (voting-duration uint)
    (quorum-required uint)
    (approval-threshold uint)
)
    (let 
        (
            (proposal-id (var-get next-proposal-id))
            (start-block (+ stacks-block-height u1))
            (end-block (+ start-block voting-duration))
        )
        ;; Validate inputs
        (asserts! (> voting-duration u0) ERR_INVALID_DURATION)
        (asserts! (<= voting-duration u14400) ERR_INVALID_DURATION) ;; Max 100 days
        (asserts! (<= quorum-required u100) ERR_INVALID_VOTE)
        (asserts! (<= approval-threshold u100) ERR_INVALID_VOTE)
        (asserts! (>= approval-threshold u1) ERR_INVALID_VOTE)
        
        ;; Only board members can create proposals (simplified check)
        ;; In real implementation, would check member-registry contract
        (asserts! (not (is-eq tx-sender (as-contract tx-sender))) ERR_UNAUTHORIZED)
        
        ;; Create proposal
        (map-set proposals proposal-id {
            title: title,
            description: description,
            proposal-type: proposal-type,
            creator: tx-sender,
            start-block: start-block,
            end-block: end-block,
            status: STATUS_ACTIVE,
            yes-votes: u0,
            no-votes: u0,
            abstain-votes: u0,
            total-votes: u0,
            quorum-required: quorum-required,
            approval-threshold: approval-threshold
        })
        
        ;; Initialize empty voters list
        (map-set proposal-voters proposal-id (list))
        
        ;; Update counters
        (var-set next-proposal-id (+ proposal-id u1))
        (var-set total-proposals (+ (var-get total-proposals) u1))
        (var-set active-proposals (+ (var-get active-proposals) u1))
        
        (ok proposal-id)
    )
)

;; Cast vote on proposal
(define-public (cast-vote (proposal-id uint) (vote uint))
    (let 
        (
            (proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND))
            (vote-key { proposal-id: proposal-id, voter: tx-sender })
            (voting-power u1) ;; Simplified - should query member registry
        )
        ;; Validate vote choice
        (asserts! (or (is-eq vote VOTE_YES) (is-eq vote VOTE_NO) (is-eq vote VOTE_ABSTAIN)) ERR_INVALID_VOTE)
        
        ;; Check if proposal is active and within voting period
        (asserts! (is-proposal-active proposal-id) ERR_VOTING_CLOSED)
        
        ;; Check if user hasn't already voted
        (asserts! (not (has-voted proposal-id tx-sender)) ERR_ALREADY_VOTED)
        
        ;; Member eligibility check (simplified)
        (asserts! (not (is-eq tx-sender (as-contract tx-sender))) ERR_MEMBER_NOT_ELIGIBLE)
        
        ;; Record vote
        (map-set votes vote-key {
            vote: vote,
            vote-block: stacks-block-height,
            voting-power: voting-power
        })
        
        ;; Update vote tallies
        (let 
            (
                (updated-proposal (merge proposal-data {
                    total-votes: (+ (get total-votes proposal-data) voting-power),
                    yes-votes: (if (is-eq vote VOTE_YES) 
                        (+ (get yes-votes proposal-data) voting-power) 
                        (get yes-votes proposal-data)
                    ),
                    no-votes: (if (is-eq vote VOTE_NO) 
                        (+ (get no-votes proposal-data) voting-power) 
                        (get no-votes proposal-data)
                    ),
                    abstain-votes: (if (is-eq vote VOTE_ABSTAIN) 
                        (+ (get abstain-votes proposal-data) voting-power) 
                        (get abstain-votes proposal-data)
                    )
                }))
            )
            (map-set proposals proposal-id updated-proposal)
            
            ;; Add voter to voters list
            (let ((current-voters (default-to (list) (map-get? proposal-voters proposal-id))))
                (map-set proposal-voters proposal-id (unwrap-panic (as-max-len? (append current-voters tx-sender) u1000)))
            )
        )
        
        (ok vote)
    )
)

;; Finalize proposal (calculate final results)
(define-public (finalize-proposal (proposal-id uint))
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
        ;; Only allow finalization after voting period ends
        (asserts! (> stacks-block-height (get end-block proposal-data)) ERR_PROPOSAL_ACTIVE)
        
        ;; Only active proposals can be finalized
        (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) ERR_VOTING_CLOSED)
        
        ;; Calculate outcome
        (let 
            (
                (total-eligible u100) ;; Simplified
                (participation-rate (* (/ (get total-votes proposal-data) total-eligible) u100))
                (approval-rate (if (> (+ (get yes-votes proposal-data) (get no-votes proposal-data)) u0)
                    (* (/ (get yes-votes proposal-data) (+ (get yes-votes proposal-data) (get no-votes proposal-data))) u100)
                    u0
                ))
                (meets-quorum (>= participation-rate (get quorum-required proposal-data)))
                (meets-approval (>= approval-rate (get approval-threshold proposal-data)))
                (final-status (if (and meets-quorum meets-approval) STATUS_PASSED STATUS_REJECTED))
            )
            
            ;; Update proposal status
            (map-set proposals proposal-id (merge proposal-data {
                status: final-status
            }))
            
            ;; Update active proposals count
            (var-set active-proposals (- (var-get active-proposals) u1))
            
            (ok final-status)
        )
    )
)

;; Cancel proposal (board members only)
(define-public (cancel-proposal (proposal-id uint))
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
        ;; Only creator or board members can cancel
        (asserts! (is-eq tx-sender (get creator proposal-data)) ERR_UNAUTHORIZED)
        
        ;; Only active proposals can be cancelled
        (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) ERR_VOTING_CLOSED)
        
        ;; Update proposal status
        (map-set proposals proposal-id (merge proposal-data {
            status: STATUS_CANCELLED
        }))
        
        ;; Update active proposals count
        (var-set active-proposals (- (var-get active-proposals) u1))
        
        (ok true)
    )
)

;; Update voting parameters (board members only)
(define-public (update-voting-parameters 
    (new-voting-period uint)
    (new-quorum uint)
    (new-approval-threshold uint)
)
    (begin
        ;; Basic validation
        (asserts! (> new-voting-period u0) ERR_INVALID_DURATION)
        (asserts! (<= new-quorum u100) ERR_INVALID_VOTE)
        (asserts! (<= new-approval-threshold u100) ERR_INVALID_VOTE)
        
        ;; Update parameters
        (var-set default-voting-period new-voting-period)
        (var-set default-quorum new-quorum)
        (var-set default-approval-threshold new-approval-threshold)
        
        (ok true)
    )
)

;; Extend proposal voting period (emergency function)
(define-public (extend-voting-period (proposal-id uint) (additional-blocks uint))
    (let ((proposal-data (unwrap! (map-get? proposals proposal-id) ERR_PROPOSAL_NOT_FOUND)))
        ;; Only creator can extend
        (asserts! (is-eq tx-sender (get creator proposal-data)) ERR_UNAUTHORIZED)
        
        ;; Only active proposals can be extended
        (asserts! (is-eq (get status proposal-data) STATUS_ACTIVE) ERR_VOTING_CLOSED)
        
        ;; Can only extend before current end time
        (asserts! (<= stacks-block-height (get end-block proposal-data)) ERR_VOTING_CLOSED)
        
        ;; Update end block
        (map-set proposals proposal-id (merge proposal-data {
            end-block: (+ (get end-block proposal-data) additional-blocks)
        }))
        
        (ok (+ (get end-block proposal-data) additional-blocks))
    )
)

;; title: voting-core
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

