; Copyright (c) 2026 Kirk Rader

(module round-robin racket/base

  (require fifo)

  (provide run-tasks
           run-tasks*
           schedule-task!
           task-yield)

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Continuation invoked by task-yield (q.v.) in order to return to the run-task
  ; loop.
  (define next-task (void))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Global FIFO queue of tasks used by run-tasks (q.v.)
  (define task-queue (make-fifo))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Run each task in the global FIFO queue in turn until the queue is empty.
  ;
  ; A task is a thunk (i.e. a procedure that takes no arguments).
  ;
  ; Sets next-task at the start of each iteration for use by task-yield.
  (define (run-tasks . tasks)
    (for-each schedule-task! tasks)
    (let loop ((result (void)))
      (call/cc
       (lambda (continue)
         (set! next-task continue)))
      (if (fifo-empty? task-queue)
          result
          (loop ((fifo-pop! task-queue))))))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Insert the given task at the end of the global FIFO queue used by run-tasks.
  (define (schedule-task! task)
    (fifo-push! task-queue task))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Schedule a new task to resume this one, then invoke the next-task
  ; continuation.
  (define (task-yield)
    (call/cc
     (lambda (resume)
       (schedule-task! (lambda () (resume (void))))
       (next-task (void)))))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Run each of the given tasks using a lexically scoped round-robin FIFO queue.
  ;
  ; This implements the same logic as run-tasks, but avoids the use global
  ; variables at the cost of imposing restrictions on the procedures that can
  ; be run as concurrent tasks.
  ;
  ; A task* is a procedure of two arguments:
  ;
  ; 1. schedule - A procedure that adds a new task* to the queue.
  ; 2. yield - A procedure that gives up the current task*'s time slice.
  ;
  ; The current task continues to run after calling the schedule procedure. The
  ; next task* in the queue is invoked by the yield procedure. The current task*
  ; resumes when the yield procedure returns, which will be when its turn comes
  ; around again in the round-robin queue.q
  (define (run-tasks* . tasks*)
    (let* ((next (void))
           (queue (make-fifo))
           (schedule (lambda (task)
                       (fifo-push! queue task)))
           (yield (lambda ()
                    (call/cc
                     (lambda (resume)
                       (schedule (lambda (s y) (resume (void))))
                       (next (void)))))))
      (for-each schedule tasks*)
      (let loop ((result (void)))
        (call/cc (lambda (continue) (set! next continue)))
        (if (fifo-empty? queue)
            result
            (loop ((fifo-pop! queue) schedule yield))))))

  (module+ test

    (require racket/list
             rackunit)

    (let ((counts (make-hash)))

      (define (make-test-task label n)
        (lambda ()
          (let loop ((count 0))
            (cond ((< count n)
                   (hash-update! counts label add1 0)
                   (task-yield)
                   (loop (+ count 1)))
                  (else
                   (list label count))))))

      (schedule-task! (make-test-task 'a 4))
      (schedule-task! (make-test-task 'b 8))
      (schedule-task! (make-test-task 'c 6))
      (check-= (fifo-length task-queue) 3 0)
      (check-equal? (run-tasks) '(b 8))
      (check-true (fifo-empty? task-queue))
      (check-= (hash-ref counts 'a) 4 0)
      (check-= (hash-ref counts 'b) 8 0)
      (check-= (hash-ref counts 'c) 6 0))

    (let* ((counts (make-hash))
           (tasks 100))

      (define (make-test-task* label n)
        (lambda (_ yield)
          (let loop ((count 0))
            (cond ((< count n)
                   (hash-update! counts label add1 0)
                   (yield)
                   (loop (+ count 1)))
                  (else
                   (list label count))))))

      (check-equal? (apply
                     run-tasks*
                     (map
                      (lambda (n)
                        (make-test-task* n n))
                      (inclusive-range 1 tasks)))
                    (list tasks tasks))
      (for ([n (inclusive-range 1 tasks)])
        (check-= (hash-ref counts n) n 0))))

  (module+ main

    (require racket/list)

    (define (make-example-task label n)
      (lambda ()
        (let loop ((count 0))
          (cond ((< count n)
                 (printf "~a ~a~n" label count)
                 (task-yield)
                 (loop (+ count 1)))
                (else
                 (list label count))))))

    (displayln
     (run-tasks
      (make-example-task 'a 2)
      (make-example-task 'b 4)
      (make-example-task 'c 3)))

    (define (make-example-task* label n)
      (lambda (_ yield)
        (let loop ((count 0))
          (cond ((< count n)
                 (printf "~a ~a~n" label count)
                 (yield)
                 (loop (+ count 1)))
                (else
                 (list label count))))))

    (displayln
     (apply
      run-tasks*
      (map
       (lambda (n)
         (make-example-task* n n))
       (inclusive-range 1 3))))))