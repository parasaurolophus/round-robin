; Copyright (c) 2026 Kirk Rader

(module round-robin racket/base

  (require fifo)

  (provide run-tasks
           schedule-task!
           task-yield)

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; FIFO queue of tasks to run.
  ;
  ; See run-tasks schedule-task
  (define task-queue (make-fifo))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Continuation to invoke in order to yield to the next queued task.
  ;
  ; See run-tasks schedule-task task-yield
  (define next-task (void))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Run each task in the FIFO queue in turn until the queue is empty.
  ;
  ; Sets next-task at the start of each iteration for use by task-yield.
  ;
  ; See schedule-task! task-yield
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
  ; Insert the given task at the end of the FIFO queue.
  ;
  ; See run-tasks task-yield
  (define (schedule-task! task)
    (fifo-push! task-queue task))

  ;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
  ; Schedule a new task to resume this one then invoke the next-task
  ; continuation.
  ;
  ; See run-tasks schedule-task!
  (define (task-yield)
    (call/cc
     (lambda (resume)
       (schedule-task! (lambda () (resume (void))))
       (next-task (void)))))

  (module+ test

    (require rackunit)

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
      (check-= (hash-ref counts 'c) 6 0)))

  (module+ main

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
      (make-example-task 'c 3)))))