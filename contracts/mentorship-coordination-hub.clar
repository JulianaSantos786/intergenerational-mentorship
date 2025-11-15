;; Mentorship Coordination Hub
;; Manages intergenerational mentor-mentee relationships, skill tracking, and community events

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-params (err u104))
(define-constant err-match-not-active (err u105))
(define-constant err-already-registered (err u106))
(define-constant err-event-full (err u107))
(define-constant err-not-participant (err u108))

;; Data Variables
(define-data-var next-mentor-id uint u1)
(define-data-var next-mentee-id uint u1)
(define-data-var next-match-id uint u1)
(define-data-var next-event-id uint u1)
(define-data-var next-session-id uint u1)

;; Data Maps

;; Mentor profiles
(define-map mentors
    principal
    {
        mentor-id: uint,
        name: (string-ascii 100),
        expertise: (string-ascii 200),
        bio: (string-ascii 500),
        active: bool,
        total-mentees: uint,
        rating: uint,
        joined-at: uint
    }
)

;; Mentee profiles
(define-map mentees
    principal
    {
        mentee-id: uint,
        name: (string-ascii 100),
        interests: (string-ascii 200),
        goals: (string-ascii 500),
        active: bool,
        current-mentor: (optional principal),
        joined-at: uint
    }
)

;; Mentorship matches
(define-map mentorship-matches
    uint
    {
        match-id: uint,
        mentor: principal,
        mentee: principal,
        start-block: uint,
        end-block: (optional uint),
        status: (string-ascii 20),
        sessions-completed: uint,
        milestones-achieved: uint
    }
)

;; Session logs
(define-map mentorship-sessions
    uint
    {
        session-id: uint,
        match-id: uint,
        date: uint,
        duration: uint,
        topics: (string-ascii 200),
        notes: (string-ascii 500),
        logged-by: principal
    }
)

;; Skills verification
(define-map verified-skills
    {mentee: principal, skill: (string-ascii 100)}
    {
        verified-by: principal,
        verified-at: uint,
        proficiency: uint
    }
)

;; Community events
(define-map community-events
    uint
    {
        event-id: uint,
        title: (string-ascii 100),
        description: (string-ascii 500),
        organizer: principal,
        date: uint,
        capacity: uint,
        registered: uint,
        active: bool
    }
)

;; Event registrations
(define-map event-registrations
    {event-id: uint, participant: principal}
    {
        registered-at: uint,
        attended: bool
    }
)

;; Feedback and ratings
(define-map mentorship-feedback
    {match-id: uint, from: principal}
    {
        rating: uint,
        feedback: (string-ascii 500),
        submitted-at: uint
    }
)

;; Read-only functions

(define-read-only (get-mentor (mentor principal))
    (map-get? mentors mentor)
)

(define-read-only (get-mentee (mentee principal))
    (map-get? mentees mentee)
)

(define-read-only (get-match (match-id uint))
    (map-get? mentorship-matches match-id)
)

(define-read-only (get-event (event-id uint))
    (map-get? community-events event-id)
)

(define-read-only (get-session (session-id uint))
    (map-get? mentorship-sessions session-id)
)

(define-read-only (is-skill-verified (mentee principal) (skill (string-ascii 100)))
    (map-get? verified-skills {mentee: mentee, skill: skill})
)

(define-read-only (is-registered-for-event (event-id uint) (participant principal))
    (map-get? event-registrations {event-id: event-id, participant: participant})
)

(define-read-only (get-feedback (match-id uint) (from principal))
    (map-get? mentorship-feedback {match-id: match-id, from: from})
)

;; Public functions

;; Register as a mentor
(define-public (register-mentor (name (string-ascii 100)) (expertise (string-ascii 200)) (bio (string-ascii 500)))
    (let
        (
            (caller tx-sender)
            (new-id (var-get next-mentor-id))
        )
        (asserts! (is-none (map-get? mentors caller)) err-already-registered)
        (asserts! (> (len name) u0) err-invalid-params)
        (map-set mentors caller {
            mentor-id: new-id,
            name: name,
            expertise: expertise,
            bio: bio,
            active: true,
            total-mentees: u0,
            rating: u5,
            joined-at: stacks-block-height
        })
        (var-set next-mentor-id (+ new-id u1))
        (ok new-id)
    )
)

;; Register as a mentee
(define-public (register-mentee (name (string-ascii 100)) (interests (string-ascii 200)) (goals (string-ascii 500)))
    (let
        (
            (caller tx-sender)
            (new-id (var-get next-mentee-id))
        )
        (asserts! (is-none (map-get? mentees caller)) err-already-registered)
        (asserts! (> (len name) u0) err-invalid-params)
        (map-set mentees caller {
            mentee-id: new-id,
            name: name,
            interests: interests,
            goals: goals,
            active: true,
            current-mentor: none,
            joined-at: stacks-block-height
        })
        (var-set next-mentee-id (+ new-id u1))
        (ok new-id)
    )
)

;; Create a mentorship match
(define-public (create-match (mentor principal) (mentee principal))
    (let
        (
            (match-id (var-get next-match-id))
            (mentor-data (unwrap! (map-get? mentors mentor) err-not-found))
            (mentee-data (unwrap! (map-get? mentees mentee) err-not-found))
        )
        (asserts! (get active mentor-data) err-invalid-params)
        (asserts! (get active mentee-data) err-invalid-params)
        (asserts! (is-none (get current-mentor mentee-data)) err-already-exists)
        
        (map-set mentorship-matches match-id {
            match-id: match-id,
            mentor: mentor,
            mentee: mentee,
            start-block: stacks-block-height,
            end-block: none,
            status: "active",
            sessions-completed: u0,
            milestones-achieved: u0
        })
        
        (map-set mentees mentee (merge mentee-data {current-mentor: (some mentor)}))
        (map-set mentors mentor (merge mentor-data {total-mentees: (+ (get total-mentees mentor-data) u1)}))
        
        (var-set next-match-id (+ match-id u1))
        (ok match-id)
    )
)

;; Log a mentorship session
(define-public (log-session (match-id uint) (duration uint) (topics (string-ascii 200)) (notes (string-ascii 500)))
    (let
        (
            (session-id (var-get next-session-id))
            (match-data (unwrap! (map-get? mentorship-matches match-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (or (is-eq caller (get mentor match-data)) (is-eq caller (get mentee match-data))) err-unauthorized)
        (asserts! (is-eq (get status match-data) "active") err-match-not-active)
        
        (map-set mentorship-sessions session-id {
            session-id: session-id,
            match-id: match-id,
            date: stacks-block-height,
            duration: duration,
            topics: topics,
            notes: notes,
            logged-by: caller
        })
        
        (map-set mentorship-matches match-id 
            (merge match-data {sessions-completed: (+ (get sessions-completed match-data) u1)})
        )
        
        (var-set next-session-id (+ session-id u1))
        (ok session-id)
    )
)

;; Verify a skill for a mentee
(define-public (verify-skill (mentee principal) (skill (string-ascii 100)) (proficiency uint))
    (let
        (
            (caller tx-sender)
            (mentor-data (unwrap! (map-get? mentors caller) err-unauthorized))
        )
        (asserts! (<= proficiency u10) err-invalid-params)
        (map-set verified-skills 
            {mentee: mentee, skill: skill}
            {
                verified-by: caller,
                verified-at: stacks-block-height,
                proficiency: proficiency
            }
        )
        (ok true)
    )
)

;; Add milestone achievement
(define-public (add-milestone (match-id uint))
    (let
        (
            (match-data (unwrap! (map-get? mentorship-matches match-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (or (is-eq caller (get mentor match-data)) (is-eq caller (get mentee match-data))) err-unauthorized)
        (map-set mentorship-matches match-id
            (merge match-data {milestones-achieved: (+ (get milestones-achieved match-data) u1)})
        )
        (ok true)
    )
)

;; Complete mentorship
(define-public (complete-mentorship (match-id uint))
    (let
        (
            (match-data (unwrap! (map-get? mentorship-matches match-id) err-not-found))
            (caller tx-sender)
            (mentee-data (unwrap! (map-get? mentees (get mentee match-data)) err-not-found))
        )
        (asserts! (is-eq caller (get mentor match-data)) err-unauthorized)
        (map-set mentorship-matches match-id
            (merge match-data {
                status: "completed",
                end-block: (some stacks-block-height)
            })
        )
        (map-set mentees (get mentee match-data)
            (merge mentee-data {current-mentor: none})
        )
        (ok true)
    )
)

;; Create community event
(define-public (create-event (title (string-ascii 100)) (description (string-ascii 500)) (date uint) (capacity uint))
    (let
        (
            (event-id (var-get next-event-id))
            (caller tx-sender)
        )
        (asserts! (> (len title) u0) err-invalid-params)
        (asserts! (> capacity u0) err-invalid-params)
        
        (map-set community-events event-id {
            event-id: event-id,
            title: title,
            description: description,
            organizer: caller,
            date: date,
            capacity: capacity,
            registered: u0,
            active: true
        })
        
        (var-set next-event-id (+ event-id u1))
        (ok event-id)
    )
)

;; Register for community event
(define-public (register-for-event (event-id uint))
    (let
        (
            (event-data (unwrap! (map-get? community-events event-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (get active event-data) err-invalid-params)
        (asserts! (< (get registered event-data) (get capacity event-data)) err-event-full)
        (asserts! (is-none (map-get? event-registrations {event-id: event-id, participant: caller})) err-already-registered)
        
        (map-set event-registrations
            {event-id: event-id, participant: caller}
            {
                registered-at: stacks-block-height,
                attended: false
            }
        )
        
        (map-set community-events event-id
            (merge event-data {registered: (+ (get registered event-data) u1)})
        )
        (ok true)
    )
)

;; Submit feedback for mentorship
(define-public (submit-feedback (match-id uint) (rating uint) (feedback (string-ascii 500)))
    (let
        (
            (match-data (unwrap! (map-get? mentorship-matches match-id) err-not-found))
            (caller tx-sender)
        )
        (asserts! (or (is-eq caller (get mentor match-data)) (is-eq caller (get mentee match-data))) err-unauthorized)
        (asserts! (<= rating u10) err-invalid-params)
        
        (map-set mentorship-feedback
            {match-id: match-id, from: caller}
            {
                rating: rating,
                feedback: feedback,
                submitted-at: stacks-block-height
            }
        )
        (ok true)
    )
)

;; Update mentor profile
(define-public (update-mentor-profile (expertise (string-ascii 200)) (bio (string-ascii 500)))
    (let
        (
            (caller tx-sender)
            (mentor-data (unwrap! (map-get? mentors caller) err-not-found))
        )
        (map-set mentors caller
            (merge mentor-data {
                expertise: expertise,
                bio: bio
            })
        )
        (ok true)
    )
)

;; Update mentee profile
(define-public (update-mentee-profile (interests (string-ascii 200)) (goals (string-ascii 500)))
    (let
        (
            (caller tx-sender)
            (mentee-data (unwrap! (map-get? mentees caller) err-not-found))
        )
        (map-set mentees caller
            (merge mentee-data {
                interests: interests,
                goals: goals
            })
        )
        (ok true)
    )
)

