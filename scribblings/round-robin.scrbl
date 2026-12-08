#lang scribble/manual
@require[@for-label[round-robin
                    fifo
                    racket/base]]

@title{round-robin}
@author{parasaurolophus}

@defmodule[round-robin]

Demonstrate a simple cooperative multitasking system using continuations.

@url["https://github.com/parasaurolophus/round-robin"]

@section[#:tag "overview"]{Overview}

In this library a task is simply a @emph{thunk}, i.e. a procedure that takes no
arguments. Tasks are added to a global queue using
@racketlink[schedule-task!]{schedule-task!}. The task queue is invoked using
@racketlink[run-tasks]{run-tasks}. The @racketlink[run-tasks]{run-tasks}
procedure removes each task from the quee and invokes it in succession, in the
order in which they were added to the queue. Any task may call
@racketlink[schedule-task!]{schedule-task!} at any point to add more tasks to
the queue. A task may also call @racketlink[task-yield]{task-yield}. Doing so
appends a new task to the queue that will resume execution of the caller using a
@racketlink[call-with-current-continuation]{continuation} then uses a global
continuation set by @racketlink[run-tasks]{run-tasks} to invoke the next task in
the queue. As the name implies, @racketlink[task-yield]{task-yield} is used by a
task to yield its current time-slice to the next task in the queue. The
@racketlink[run-tasks]{run-tasks} procedure returns the value of the last task
to complete once the scheduled task queue is empty.

For example:

@racketblock[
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
        (make-example-task 'c 3)))]

which produces the result:

@racketresultblock[
a 0
b 0
c 0
a 1
b 1
c 1
b 2
c 2
b 3
(b 4)]

As can be seen from the preceding, execution of the three example tasks is
interleaved due to the fact that each calls @racketlink[task-yield]{task-yield}
in its inner loop.

@section[#:tag "api"]{API}

@defproc[(run-tasks [thunk procedure?] ...) any]{
    Invoke @racketlink[schedule-task!]{schedule-task!} for each of the given
    @emph{thunks} then execute all tasks, in turn, until the queue is empty.

    Each task @emph{thunk} will be invoked in a context where
    @racketlink[task-yield]{task-yield} (q.v.) will work as expected.

    @tt{run-tasks} returns the value returned by the last task to complete or
    @tt{#<void>} if it is called with no arguments when the queue is empty.
}

@defproc[(schedule-task! [thunk procedure?]) void?]{
    Append the given @emph{thunk} to the end of the scheduled task queue.
}

@defproc[(task-yield) void?]{
    Schedule a task that will resume the caller then invoke a continuation that
    returns to the @racketlink[run-tasks]{run-tasks} loop.

    I.e. this procedure yields the caller's current time slice to the next task
    in the queue after having scheduled a task to resume itself.
}