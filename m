From: Ackerley Tng <ackerleytng@google.com>
Date: Wed, 09 Dec 2026 08:38:43 -0800
Subject: [PATCH v2 3/9] selftests: futex: Drop test metadata plumbing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261209-selftest-teardown-from-anywhere-v2-3-fa01689bdf1a@google.com>
References: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
In-Reply-To: <20261209-selftest-teardown-from-anywhere-v2-0-fa01689bdf1a@google.com>
To: Shuah Khan <shuah@kernel.org>, Kees Cook <kees@kernel.org>, 
 Andy Lutomirski <luto@amacapital.net>, Will Drewry <wad@chromium.org>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Peter Zijlstra <peterz@infradead.org>, Darren Hart <dvhart@infradead.org>, 
 Davidlohr Bueso <dave@stgolabs.net>, 
 =?utf-8?q?Andr=C3=A9_Almeida?= <andrealmeid@igalia.com>, 
 Paolo Bonzini <pbonzini@redhat.com>, 
 Sean Christopherson <seanjc@google.com>, 
 David Matlack <dmatlack@google.com>, Alex Williamson <alex@shazbot.org>, 
 Kuniyuki Iwashima <kuniyu@google.com>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Willem de Bruijn <willemb@google.com>, Simon Horman <horms@kernel.org>, 
 Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: linux-kselftest@vger.kernel.org, linux-kernel@vger.kernel.org, 
 kvm@vger.kernel.org, netdev@vger.kernel.org, linux-nfs@vger.kernel.org, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <thomas.weissschuh@linutronix.de>, 
 =?utf-8?q?Thomas_Wei=C3=9Fschuh?= <linux@weissschuh.net>, 
 Ackerley Tng <ackerleytng@google.com>
X-Mailer: b4 0.17-dev
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796834577; l=28550;
 i=ackerleytng@google.com; s=20260225; h=from:subject:message-id;
 bh=q4VuBjYtkfv3Rsswgscwu1iQed5hXK2blbMKbe53aJY=;
 b=Kl50qhNHJfLGDqZQ5F2woMVFZ7tFc3CArLWRZfH1yWbTmPpJFKOIn5f1JHvVqEu+AWyXu30Le
 bRQJDTIxqRDC1lE7n3V8TiITle6pZELgkqWa0exUjDof0tisEY/z8mz
X-Developer-Key: i=ackerleytng@google.com; a=ed25519;
 pk=sAZDYXdm6Iz8FHitpHeFlCMXwabodTm7p8/3/8xUxuU=
X-Endpoint-Received: by B4 Relay for ackerleytng@google.com/20260225 with auth_id=649
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that the selftest harness tracks the active test metadata globally,
futex test helpers and worker threads no longer need the test metadata
pointer passed through function parameters or bundled into thread
argument structures.

Remove the now-unused local metadata variables (which otherwise trigger
unused variable warnings under -Wall), drop the unnecessary metadata
fields and parameters across the futex tests, and remove the heap
allocated child argument wrapper that only existed to carry the
metadata pointer alongside the thread argument.

No functional change intended.

Signed-off-by: Ackerley Tng <ackerleytng@google.com>
---
 .../selftests/futex/functional/futex_numa_mpol.c   | 26 ++++-----
 .../selftests/futex/functional/futex_priv_hash.c   | 50 ++++++++--------
 .../selftests/futex/functional/futex_requeue.c     | 12 ++--
 .../selftests/futex/functional/futex_requeue_pi.c  | 18 ++----
 .../functional/futex_requeue_pi_mismatched_ops.c   |  4 +-
 .../functional/futex_requeue_pi_signal_restart.c   |  5 +-
 .../selftests/futex/functional/futex_wait.c        |  5 --
 .../functional/futex_wait_private_mapped_file.c    |  3 +-
 .../futex/functional/futex_wait_timeout.c          |  3 +-
 .../functional/futex_wait_uninitialized_heap.c     |  3 +-
 .../selftests/futex/functional/futex_waitv.c       |  5 +-
 .../selftests/futex/functional/robust_list.c       | 68 +++++-----------------
 .../testing/selftests/futex/include/futex_thread.h |  7 +--
 13 files changed, 73 insertions(+), 136 deletions(-)

diff --git a/tools/testing/selftests/futex/functional/futex_numa_mpol.c b/tools/testing/selftests/futex/functional/futex_numa_mpol.c
index 4ffcf41efe1ff..3109338f8bbf8 100644
--- a/tools/testing/selftests/futex/functional/futex_numa_mpol.c
+++ b/tools/testing/selftests/futex/functional/futex_numa_mpol.c
@@ -55,7 +55,7 @@ static void *thread_lock_fn(void *arg)
 	return NULL;
 }
 
-static void create_max_threads(struct __test_metadata *_metadata, void *futex_ptr)
+static void create_max_threads(void *futex_ptr)
 {
 	int i, ret;
 
@@ -69,7 +69,7 @@ static void create_max_threads(struct __test_metadata *_metadata, void *futex_pt
 	}
 }
 
-static void join_max_threads(struct __test_metadata *_metadata)
+static void join_max_threads(void)
 {
 	int i, ret;
 
@@ -80,13 +80,13 @@ static void join_max_threads(struct __test_metadata *_metadata)
 	}
 }
 
-static void __test_futex(struct __test_metadata *_metadata, void *futex_ptr, int err_value,
+static void __test_futex(void *futex_ptr, int err_value,
 			 unsigned int futex_flags)
 {
 	int to_wake, ret, i;
 
 	pthread_barrier_init(&barrier_main, NULL, MAX_THREADS + 1);
-	create_max_threads(_metadata, futex_ptr);
+	create_max_threads(futex_ptr);
 	pthread_barrier_wait(&barrier_main);
 	to_wake = MAX_THREADS;
 
@@ -120,7 +120,7 @@ static void __test_futex(struct __test_metadata *_metadata, void *futex_ptr, int
 		to_wake -= ret;
 
 	} while (to_wake);
-	join_max_threads(_metadata);
+	join_max_threads();
 
 	for (i = 0; i < MAX_THREADS; i++) {
 		if (err_value) {
@@ -135,9 +135,9 @@ static void __test_futex(struct __test_metadata *_metadata, void *futex_ptr, int
 	}
 }
 
-static void test_futex(struct __test_metadata *_metadata, void *futex_ptr, int err_value)
+static void test_futex(void *futex_ptr, int err_value)
 {
-	__test_futex(_metadata, futex_ptr, err_value, FUTEX2_SIZE_U32 | FUTEX_PRIVATE_FLAG | FUTEX2_NUMA);
+	__test_futex(futex_ptr, err_value, FUTEX2_SIZE_U32 | FUTEX_PRIVATE_FLAG | FUTEX2_NUMA);
 }
 
 TEST(futex_numa_mpol)
@@ -159,30 +159,30 @@ TEST(futex_numa_mpol)
 	TH_LOG("Regular test");
 	futex_numa->futex = 0;
 	futex_numa->numa = FUTEX_NO_NODE;
-	test_futex(_metadata, futex_ptr, 0);
+	test_futex(futex_ptr, 0);
 
 	EXPECT_NE(futex_numa->numa, FUTEX_NO_NODE)
 		TH_LOG("NUMA node is left uninitialized");
 
 	/* FUTEX2_NUMA futex must be 8-byte aligned */
 	TH_LOG("Mis-aligned futex");
-	test_futex(_metadata, futex_ptr + mem_size - 4, EINVAL);
+	test_futex(futex_ptr + mem_size - 4, EINVAL);
 
 	TH_LOG("Memory out of range");
-	test_futex(_metadata, futex_ptr + mem_size, EFAULT);
+	test_futex(futex_ptr + mem_size, EFAULT);
 
 	futex_numa->numa = FUTEX_NO_NODE;
 	mprotect(futex_ptr, mem_size, PROT_READ);
 	TH_LOG("Memory, RO");
-	test_futex(_metadata, futex_ptr, EFAULT);
+	test_futex(futex_ptr, EFAULT);
 
 	mprotect(futex_ptr, mem_size, PROT_NONE);
 	TH_LOG("Memory, no access");
-	test_futex(_metadata, futex_ptr, EFAULT);
+	test_futex(futex_ptr, EFAULT);
 
 	mprotect(futex_ptr, mem_size, PROT_READ | PROT_WRITE);
 	TH_LOG("Memory back to RW");
-	test_futex(_metadata, futex_ptr, 0);
+	test_futex(futex_ptr, 0);
 
 	/* MPOL test. Does not work as expected */
 #ifdef LIBNUMA_VER_SUFFICIENT
diff --git a/tools/testing/selftests/futex/functional/futex_priv_hash.c b/tools/testing/selftests/futex/functional/futex_priv_hash.c
index a8742e2045402..8aad648061f08 100644
--- a/tools/testing/selftests/futex/functional/futex_priv_hash.c
+++ b/tools/testing/selftests/futex/functional/futex_priv_hash.c
@@ -40,7 +40,7 @@ static int futex_hash_slots_get(void)
 	return prctl(PR_FUTEX_HASH, PR_FUTEX_HASH_GET_SLOTS);
 }
 
-static void futex_hash_slots_set_verify(struct __test_metadata *_metadata, int slots)
+static void futex_hash_slots_set_verify(int slots)
 {
 	int ret;
 
@@ -55,7 +55,7 @@ static void futex_hash_slots_set_verify(struct __test_metadata *_metadata, int s
 	}
 }
 
-static void futex_hash_slots_set_must_fail(struct __test_metadata *_metadata, int slots)
+static void futex_hash_slots_set_must_fail(int slots)
 {
 	int ret;
 
@@ -80,7 +80,7 @@ static void *thread_lock_fn(void *arg)
 	return NULL;
 }
 
-static void create_max_threads(struct __test_metadata *_metadata, void *(*thread_fn)(void *))
+static void create_max_threads(void *(*thread_fn)(void *))
 {
 	int i, ret;
 
@@ -91,7 +91,7 @@ static void create_max_threads(struct __test_metadata *_metadata, void *(*thread
 	}
 }
 
-static void join_max_threads(struct __test_metadata *_metadata)
+static void join_max_threads(void)
 {
 	int i, ret;
 
@@ -105,7 +105,7 @@ static void join_max_threads(struct __test_metadata *_metadata)
 #define SEC_IN_NSEC	1000000000
 #define MSEC_IN_NSEC	1000000
 
-static void futex_dummy_op(struct __test_metadata *_metadata)
+static void futex_dummy_op(void)
 {
 	pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
 	struct timespec timeout;
@@ -172,7 +172,7 @@ TEST(priv_hash)
 		TH_LOG("pthread_mutex_lock failed: %s", strerror(errno));
 
 	counter = 0;
-	create_max_threads(_metadata, thread_lock_fn);
+	create_max_threads(thread_lock_fn);
 	pthread_barrier_wait(&barrier_main);
 
 	/*
@@ -196,7 +196,7 @@ TEST(priv_hash)
 			 * sleep for 100ms and issue a futex operation.
 			 */
 			if (retry > 0) {
-				futex_dummy_op(_metadata);
+				futex_dummy_op();
 				goto retry_getslots;
 			}
 			EXPECT_NE(futex_slots1, futex_slotsn) {
@@ -210,18 +210,18 @@ TEST(priv_hash)
 	ret = pthread_mutex_unlock(&global_lock);
 
 	/* Once the user changes it, it has to be what is set */
-	futex_hash_slots_set_verify(_metadata, 2);
-	futex_hash_slots_set_verify(_metadata, 4);
-	futex_hash_slots_set_verify(_metadata, 8);
-	futex_hash_slots_set_verify(_metadata, 32);
-	futex_hash_slots_set_verify(_metadata, 16);
+	futex_hash_slots_set_verify(2);
+	futex_hash_slots_set_verify(4);
+	futex_hash_slots_set_verify(8);
+	futex_hash_slots_set_verify(32);
+	futex_hash_slots_set_verify(16);
 
 	ret = futex_hash_slots_set(15);
 	EXPECT_LT(ret, 0)
 		TH_LOG("Use 15 slots should fail but succeeded");
 
-	futex_hash_slots_set_verify(_metadata, 2);
-	join_max_threads(_metadata);
+	futex_hash_slots_set_verify(2);
+	join_max_threads();
 
 	EXPECT_EQ(counter, MAX_THREADS)
 		TH_LOG("Created and waited for %d of %d threads", counter, MAX_THREADS);
@@ -232,15 +232,15 @@ TEST(priv_hash)
 	ASSERT_EQ(ret, 0)
 		TH_LOG("pthread_barrier_init failed: %s", strerror(errno));
 
-	create_max_threads(_metadata, thread_lock_fn);
-	join_max_threads(_metadata);
+	create_max_threads(thread_lock_fn);
+	join_max_threads();
 
 	ret = futex_hash_slots_get();
 	EXPECT_EQ(ret, 2)
 		TH_LOG("No more auto-resize after manual setting, got %d", ret);
 
-	futex_hash_slots_set_must_fail(_metadata, 1 << 29);
-	futex_hash_slots_set_verify(_metadata, 4);
+	futex_hash_slots_set_must_fail(1 << 29);
+	futex_hash_slots_set_verify(4);
 
 	/*
 	 * Once the global hash has been requested, then this requested can not
@@ -250,18 +250,18 @@ TEST(priv_hash)
 	ASSERT_EQ(ret, 0)
 		TH_LOG("Global hash request failed: %s", strerror(errno));
 
-	futex_hash_slots_set_must_fail(_metadata, 4);
-	futex_hash_slots_set_must_fail(_metadata, 8);
-	futex_hash_slots_set_must_fail(_metadata, 8);
-	futex_hash_slots_set_must_fail(_metadata, 0);
-	futex_hash_slots_set_must_fail(_metadata, 6);
+	futex_hash_slots_set_must_fail(4);
+	futex_hash_slots_set_must_fail(8);
+	futex_hash_slots_set_must_fail(8);
+	futex_hash_slots_set_must_fail(0);
+	futex_hash_slots_set_must_fail(6);
 
 	ret = pthread_barrier_init(&barrier_main, NULL, MAX_THREADS);
 	ASSERT_EQ(ret, 0)
 		TH_LOG("pthread_barrier_init failed: %s", strerror(errno));
 
-	create_max_threads(_metadata, thread_lock_fn);
-	join_max_threads(_metadata);
+	create_max_threads(thread_lock_fn);
+	join_max_threads();
 
 	ret = futex_hash_slots_get();
 	EXPECT_EQ(ret, 0)
diff --git a/tools/testing/selftests/futex/functional/futex_requeue.c b/tools/testing/selftests/futex/functional/futex_requeue.c
index cc31f051765d6..070ee92912d98 100644
--- a/tools/testing/selftests/futex/functional/futex_requeue.c
+++ b/tools/testing/selftests/futex/functional/futex_requeue.c
@@ -14,7 +14,6 @@
 #include "kselftest_harness.h"
 
 struct waiter_args {
-	struct __test_metadata	*_metadata;
 	unsigned int		n_threads;
 };
 
@@ -22,12 +21,9 @@ volatile futex_t *f1;
 
 static int waiterfn(void *arg)
 {
-	struct __test_metadata *_metadata;
 	struct waiter_args *wargs = arg;
 	struct timespec to = { };
 	int res;
-
-	_metadata = wargs->_metadata;
 	to.tv_sec = (wargs->n_threads + 1) * WAIT_FOR_THREAD_SECS;
 
 	res = futex_wait(f1, *f1, &to, 0);
@@ -41,7 +37,7 @@ static int waiterfn(void *arg)
 
 TEST(requeue_single)
 {
-	struct waiter_args wargs = { ._metadata = _metadata, .n_threads = 1 };
+	struct waiter_args wargs = { .n_threads = 1 };
 	struct futex_thread waiter;
 	volatile futex_t _f1 = 0;
 	volatile futex_t f2 = 0;
@@ -54,7 +50,7 @@ TEST(requeue_single)
 	ASSERT_EQ(futex_thread_create(&waiter, waiterfn, &wargs), 0)
 		TH_LOG("pthread_create failed");
 
-	ASSERT_EQ(futex_wait_for_thread(&waiter, _metadata), 0)
+	ASSERT_EQ(futex_wait_for_thread(&waiter), 0)
 		TH_LOG("Wait for thread failed");
 
 	EXPECT_EQ(futex_cmp_requeue(f1, 0, &f2, 0, 1, 0), 1);
@@ -65,7 +61,7 @@ TEST(requeue_single)
 
 TEST(requeue_multiple)
 {
-	struct waiter_args wargs = { ._metadata = _metadata, .n_threads = 10 };
+	struct waiter_args wargs = { .n_threads = 10 };
 	struct futex_thread waiter[10];
 	volatile futex_t _f1 = 0;
 	volatile futex_t f2 = 0;
@@ -82,7 +78,7 @@ TEST(requeue_multiple)
 	}
 
 	for (int i = 0; i < 10; i++) {
-		ASSERT_EQ(futex_wait_for_thread(&waiter[i], _metadata), 0)
+		ASSERT_EQ(futex_wait_for_thread(&waiter[i]), 0)
 			TH_LOG("Wait for waiter thread %d failed", i);
 	}
 
diff --git a/tools/testing/selftests/futex/functional/futex_requeue_pi.c b/tools/testing/selftests/futex/functional/futex_requeue_pi.c
index 65326cbef3a44..775514c55c67c 100644
--- a/tools/testing/selftests/futex/functional/futex_requeue_pi.c
+++ b/tools/testing/selftests/futex/functional/futex_requeue_pi.c
@@ -43,13 +43,12 @@ futex_t f2 = FUTEX_INITIALIZER;
 futex_t wake_complete = FUTEX_INITIALIZER;
 
 struct thread_arg {
-	struct __test_metadata	*_metadata;
 	long			id;
 	struct timespec		*timeout;
 	int			lock;
 	int			ret;
 };
-#define THREAD_ARG_INITIALIZER { NULL, 0, NULL, 0, 0 }
+#define THREAD_ARG_INITIALIZER { 0, NULL, 0, 0 }
 
 FIXTURE(args)
 {
@@ -119,7 +118,7 @@ FIXTURE_VARIANT_ADD_TIMEOUT(5000);
 FIXTURE_VARIANT_ADD_TIMEOUT(500000);
 FIXTURE_VARIANT_ADD_TIMEOUT(2000000000);
 
-int create_rt_thread(struct __test_metadata *_metadata, pthread_t *pth, void*(*func)(void *), void *arg,
+int create_rt_thread(pthread_t *pth, void*(*func)(void *), void *arg,
 		     int policy, int prio)
 {
 	int ret;
@@ -153,7 +152,6 @@ int create_rt_thread(struct __test_metadata *_metadata, pthread_t *pth, void*(*f
 void *waiterfn(void *arg)
 {
 	struct thread_arg *args = (struct thread_arg *)arg;
-	struct __test_metadata *_metadata = args->_metadata;
 	futex_t old_val;
 
 	TH_LOG("Waiter %ld: running", args->id);
@@ -190,7 +188,6 @@ void *waiterfn(void *arg)
 void *broadcast_wakerfn(void *arg)
 {
 	struct thread_arg *args = (struct thread_arg *)arg;
-	struct __test_metadata *_metadata = args->_metadata;
 	int nr_requeue = INT_MAX;
 	int task_count = 0;
 	futex_t old_val;
@@ -240,7 +237,6 @@ void *broadcast_wakerfn(void *arg)
 void *signal_wakerfn(void *arg)
 {
 	struct thread_arg *args = (struct thread_arg *)arg;
-	struct __test_metadata *_metadata = args->_metadata;
 	unsigned int old_val;
 	int nr_requeue = 0;
 	int task_count = 0;
@@ -304,7 +300,6 @@ void *signal_wakerfn(void *arg)
 void *third_party_blocker(void *arg)
 {
 	struct thread_arg *args = (struct thread_arg *)arg;
-	struct __test_metadata *_metadata = args->_metadata;
 	int ret2 = 0;
 
 	args->ret = futex_lock_pi(&f2, NULL, 0, FUTEX_PRIVATE_FLAG);
@@ -357,23 +352,20 @@ TEST_F(args, futex_requeue_pi)
 		wakerfn = broadcast_wakerfn;
 
 	if (third_party_owner) {
-		blocker_arg._metadata = _metadata;
-		create_rt_thread(_metadata, &blocker, third_party_blocker,
+		create_rt_thread(&blocker, third_party_blocker,
 				 (void *)&blocker_arg, SCHED_FIFO, 1);
 	}
 
 	atomic_set(&waiters_woken, 0);
 	for (i = 0; i < THREAD_MAX; i++) {
-		args[i]._metadata = _metadata;
 		args[i].id = i;
 		args[i].timeout = tsp;
 		TH_LOG("Starting thread %d", i);
-		create_rt_thread(_metadata, &waiter[i], waiterfn, (void *)&args[i],
+		create_rt_thread(&waiter[i], waiterfn, (void *)&args[i],
 				 SCHED_FIFO, 1);
 	}
-	waker_arg._metadata = _metadata;
 	waker_arg.lock = lock;
-	create_rt_thread(_metadata, &waker, wakerfn, (void *)&waker_arg, SCHED_FIFO, 1);
+	create_rt_thread(&waker, wakerfn, (void *)&waker_arg, SCHED_FIFO, 1);
 
 	/* Wait for threads to finish */
 	/* Store the first error or failure encountered in waiter_ret */
diff --git a/tools/testing/selftests/futex/functional/futex_requeue_pi_mismatched_ops.c b/tools/testing/selftests/futex/functional/futex_requeue_pi_mismatched_ops.c
index 35bb8a807bb9c..30f1344b7a8c8 100644
--- a/tools/testing/selftests/futex/functional/futex_requeue_pi_mismatched_ops.c
+++ b/tools/testing/selftests/futex/functional/futex_requeue_pi_mismatched_ops.c
@@ -33,8 +33,6 @@ int child_ret;
 
 void *blocking_child(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
-
 	child_ret = futex_wait(&f1, f1, NULL, FUTEX_PRIVATE_FLAG);
 	if (child_ret < 0) {
 		child_ret = -errno;
@@ -49,7 +47,7 @@ TEST(requeue_pi_mismatched_ops)
 	pthread_t child;
 	int ret;
 
-	ASSERT_EQ(pthread_create(&child, NULL, blocking_child, _metadata), 0)
+	ASSERT_EQ(pthread_create(&child, NULL, blocking_child, NULL), 0)
 		TH_LOG("pthread_create failed");
 
 	/* Allow the child to block in the kernel. */
diff --git a/tools/testing/selftests/futex/functional/futex_requeue_pi_signal_restart.c b/tools/testing/selftests/futex/functional/futex_requeue_pi_signal_restart.c
index 4933612a7b55c..2c67dd8a46e35 100644
--- a/tools/testing/selftests/futex/functional/futex_requeue_pi_signal_restart.c
+++ b/tools/testing/selftests/futex/functional/futex_requeue_pi_signal_restart.c
@@ -37,7 +37,7 @@ atomic_t requeued = ATOMIC_INITIALIZER;
 
 int waiter_ret;
 
-int create_rt_thread(struct __test_metadata *_metadata, pthread_t *pth, void*(*func)(void *),
+int create_rt_thread(pthread_t *pth, void*(*func)(void *),
 		     void *arg, int policy, int prio)
 {
 	struct sched_param schedp;
@@ -74,7 +74,6 @@ void handle_signal(int signo)
 
 void *waiterfn(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
 	unsigned int old_val;
 	int res;
 
@@ -111,7 +110,7 @@ TEST(futex_requeue_pi_signal_restart)
 
 	TH_LOG("m1:f2: %x", f2);
 	TH_LOG("Creating waiter");
-	create_rt_thread(_metadata, &waiter, waiterfn, _metadata, SCHED_FIFO, 1);
+	create_rt_thread(&waiter, waiterfn, NULL, SCHED_FIFO, 1);
 
 	TH_LOG("Calling FUTEX_LOCK_PI on f2=%x @ %p", f2, &f2);
 	TH_LOG("m2:f2: %x", f2);
diff --git a/tools/testing/selftests/futex/functional/futex_wait.c b/tools/testing/selftests/futex/functional/futex_wait.c
index 5292f5d2c3b58..1e38b94916f4b 100644
--- a/tools/testing/selftests/futex/functional/futex_wait.c
+++ b/tools/testing/selftests/futex/functional/futex_wait.c
@@ -21,14 +21,12 @@
 void *futex;
 
 struct waiter_args {
-	struct __test_metadata	*_metadata;
 	unsigned int		flags;
 };
 
 static void *waiterfn(void *arg)
 {
 	struct waiter_args *args = (struct waiter_args *)arg;
-	struct __test_metadata *_metadata = args->_metadata;
 	struct timespec to;
 	int res;
 
@@ -52,7 +50,6 @@ TEST(private_futex)
 	pthread_t waiter;
 	int res;
 
-	args->_metadata = _metadata;
 	args->flags = FUTEX_PRIVATE_FLAG;
 	futex = &f_private;
 
@@ -78,7 +75,6 @@ TEST(anon_page)
 	pthread_t waiter;
 	int res, shm_id;
 
-	args->_metadata = _metadata;
 	args->flags = 0;
 
 	/* Testing an anon page shared memory */
@@ -127,7 +123,6 @@ TEST(file_backed)
 	int res, fd;
 	void *shm;
 
-	args->_metadata = _metadata;
 	args->flags = 0;
 
 	/* Testing a file backed shared memory */
diff --git a/tools/testing/selftests/futex/functional/futex_wait_private_mapped_file.c b/tools/testing/selftests/futex/functional/futex_wait_private_mapped_file.c
index a9f7a02e3a0b7..79096db216f0f 100644
--- a/tools/testing/selftests/futex/functional/futex_wait_private_mapped_file.c
+++ b/tools/testing/selftests/futex/functional/futex_wait_private_mapped_file.c
@@ -42,7 +42,6 @@ struct timespec wait_timeout = { .tv_sec = 5, .tv_nsec = 0};
 
 void *thr_futex_wait(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
 	int ret;
 
 	TH_LOG("futex wait");
@@ -67,7 +66,7 @@ TEST(wait_private_mapped_file)
 	pthread_t thr;
 	int res;
 
-	res = pthread_create(&thr, NULL, thr_futex_wait, _metadata);
+	res = pthread_create(&thr, NULL, thr_futex_wait, NULL);
 	ASSERT_EQ(res, 0)
 		TH_LOG("pthread_create error");
 
diff --git a/tools/testing/selftests/futex/functional/futex_wait_timeout.c b/tools/testing/selftests/futex/functional/futex_wait_timeout.c
index 6e6e770fe96ad..a9ff140c283bc 100644
--- a/tools/testing/selftests/futex/functional/futex_wait_timeout.c
+++ b/tools/testing/selftests/futex/functional/futex_wait_timeout.c
@@ -31,7 +31,6 @@ static pthread_barrier_t barrier;
  */
 void *get_pi_lock(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
 	int ret;
 	volatile futex_t lock = 0;
 
@@ -122,7 +121,7 @@ TEST(lock_pi)
 
 	/* Create a thread that will lock forever so any waiter will timeout */
 	pthread_barrier_init(&barrier, NULL, 2);
-	ASSERT_EQ(pthread_create(&thread, NULL, get_pi_lock, _metadata), 0)
+	ASSERT_EQ(pthread_create(&thread, NULL, get_pi_lock, NULL), 0)
 		TH_LOG("pthread_create failed");
 
 	/* Wait until the other thread calls futex_lock_pi() */
diff --git a/tools/testing/selftests/futex/functional/futex_wait_uninitialized_heap.c b/tools/testing/selftests/futex/functional/futex_wait_uninitialized_heap.c
index bbffc23e0006a..959f276bd18c4 100644
--- a/tools/testing/selftests/futex/functional/futex_wait_uninitialized_heap.c
+++ b/tools/testing/selftests/futex/functional/futex_wait_uninitialized_heap.c
@@ -41,7 +41,6 @@ void *buf;
 
 void *wait_thread(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
 	int res;
 
 	child_ret = true;
@@ -69,7 +68,7 @@ TEST(futex_wait_uninitialized_heap)
 	ASSERT_NE(buf, MAP_FAILED)
 		TH_LOG("mmap failed: %s", strerror(errno));
 
-	ret = pthread_create(&thr, NULL, wait_thread, _metadata);
+	ret = pthread_create(&thr, NULL, wait_thread, NULL);
 	ASSERT_EQ(ret, 0)
 		TH_LOG("pthread_create failed");
 
diff --git a/tools/testing/selftests/futex/functional/futex_waitv.c b/tools/testing/selftests/futex/functional/futex_waitv.c
index 4858d5faeecfc..37b27e5809aa0 100644
--- a/tools/testing/selftests/futex/functional/futex_waitv.c
+++ b/tools/testing/selftests/futex/functional/futex_waitv.c
@@ -28,7 +28,6 @@ u_int32_t futexes[NR_FUTEXES] = {0};
 
 void *waiterfn(void *arg)
 {
-	struct __test_metadata *_metadata = (struct __test_metadata *)arg;
 	struct timespec to;
 	int res;
 
@@ -66,7 +65,7 @@ TEST(private_waitv)
 	}
 
 	/* Private waitv */
-	ASSERT_EQ(pthread_create(&waiter, NULL, waiterfn, _metadata), 0)
+	ASSERT_EQ(pthread_create(&waiter, NULL, waiterfn, NULL), 0)
 		TH_LOG("pthread_create failed");
 
 	usleep(WAKE_WAIT_US);
@@ -104,7 +103,7 @@ TEST(shared_waitv)
 		waitv[i].__reserved = 0;
 	}
 
-	ASSERT_EQ(pthread_create(&waiter, NULL, waiterfn, _metadata), 0)
+	ASSERT_EQ(pthread_create(&waiter, NULL, waiterfn, NULL), 0)
 		TH_LOG("pthread_create failed");
 
 	usleep(WAKE_WAIT_US);
diff --git a/tools/testing/selftests/futex/functional/robust_list.c b/tools/testing/selftests/futex/functional/robust_list.c
index 87217c5493619..26ac7cc2accd9 100644
--- a/tools/testing/selftests/futex/functional/robust_list.c
+++ b/tools/testing/selftests/futex/functional/robust_list.c
@@ -78,39 +78,24 @@ struct lock_struct {
 	struct robust_list	list;
 };
 
-struct child_args {
-	struct __test_metadata	*_metadata;
-	void			*arg;
-};
-
 /*
  * Helper function to spawn a child thread. Returns -1 on error, pid on success
  */
-static int create_child(struct __test_metadata *_metadata, int (*fn)(void *arg), void *arg)
+static int create_child(int (*fn)(void *arg), void *arg)
 {
-	struct child_args *cargs = malloc(sizeof(*cargs));
 	char *stack;
 	pid_t pid;
 
-	if (!cargs)
-		return -1;
-	cargs->_metadata = _metadata;
-	cargs->arg = arg;
-
 	stack = mmap(NULL, STACK_SIZE, PROT_READ | PROT_WRITE,
 		     MAP_PRIVATE | MAP_ANONYMOUS | MAP_STACK, -1, 0);
-	if (stack == MAP_FAILED) {
-		free(cargs);
+	if (stack == MAP_FAILED)
 		return -1;
-	}
 
 	stack += STACK_SIZE;
 
-	pid = clone(fn, stack, CLONE_VM | SIGCHLD, cargs);
-	if (pid == -1) {
-		free(cargs);
+	pid = clone(fn, stack, CLONE_VM | SIGCHLD, arg);
+	if (pid == -1)
 		return -1;
-	}
 
 	return pid;
 }
@@ -199,14 +184,10 @@ static int mutex_lock(struct lock_struct *lock, struct robust_list_head *head, b
  */
 static int child_fn_lock(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct __test_metadata *_metadata = cargs->_metadata;
-	struct lock_struct *lock = cargs->arg;
+	struct lock_struct *lock = arg;
 	struct robust_list_head head;
 	int ret;
 
-	free(cargs);
-
 	ret = set_list(&head);
 	ASSERT_EQ(ret, 0)
 		TH_LOG("set_robust_list error");
@@ -250,7 +231,7 @@ TEST(test_robustness)
 	ret = pthread_barrier_init(&barrier, NULL, 2);
 	ASSERT_EQ(ret, 0);
 
-	pid = create_child(_metadata, &child_fn_lock, &lock);
+	pid = create_child(&child_fn_lock, &lock);
 	ASSERT_NE(pid, -1);
 
 	pthread_barrier_wait(&barrier);
@@ -324,13 +305,9 @@ TEST(test_get_robust_list_self)
 
 static int child_list(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct __test_metadata *_metadata = cargs->_metadata;
-	struct robust_list_head *head = cargs->arg;
+	struct robust_list_head *head = arg;
 	int ret;
 
-	free(cargs);
-
 	ret = set_robust_list(head, sizeof(*head));
 	ASSERT_EQ(ret, 0)
 		TH_LOG("set_robust_list error");
@@ -363,7 +340,7 @@ TEST(test_get_robust_list_child)
 	ret = pthread_barrier_init(&barrier2, NULL, 2);
 	ASSERT_EQ(ret, 0);
 
-	tid = create_child(_metadata, &child_list, &head);
+	tid = create_child(&child_list, &head);
 	ASSERT_NE(tid, -1);
 
 	pthread_barrier_wait(&barrier);
@@ -384,14 +361,10 @@ TEST(test_get_robust_list_child)
 
 static int child_fn_lock_with_error(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct __test_metadata *_metadata = cargs->_metadata;
-	struct lock_struct *lock = cargs->arg;
+	struct lock_struct *lock = arg;
 	struct robust_list_head head;
 	int ret;
 
-	free(cargs);
-
 	ret = set_list(&head);
 	ASSERT_EQ(ret, 0)
 		TH_LOG("set_robust_list error");
@@ -426,7 +399,7 @@ TEST(test_set_list_op_pending)
 	ret = pthread_barrier_init(&barrier, NULL, 2);
 	ASSERT_EQ(ret, 0);
 
-	ret = create_child(_metadata, &child_fn_lock_with_error, &lock);
+	ret = create_child(&child_fn_lock_with_error, &lock);
 	ASSERT_NE(ret, -1);
 
 	pthread_barrier_wait(&barrier);
@@ -447,13 +420,10 @@ TEST(test_set_list_op_pending)
 
 static int child_lock_holder(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct lock_struct *locks = cargs->arg;
+	struct lock_struct *locks = arg;
 	struct robust_list_head head;
 	int i;
 
-	free(cargs);
-
 	set_list(&head);
 
 	for (i = 0; i < CHILD_NR; i++) {
@@ -472,14 +442,10 @@ static int child_lock_holder(void *arg)
 
 static int child_wait_lock(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct __test_metadata *_metadata = cargs->_metadata;
-	struct lock_struct *lock = cargs->arg;
+	struct lock_struct *lock = arg;
 	struct robust_list_head head;
 	int ret;
 
-	free(cargs);
-
 	pthread_barrier_wait(&barrier2);
 	ret = mutex_lock(lock, &head, false);
 	ASSERT_EQ(ret, 0)
@@ -506,14 +472,14 @@ TEST(test_robust_list_multiple_elements)
 	ret = pthread_barrier_init(&barrier2, NULL, CHILD_NR + 1);
 	ASSERT_EQ(ret, 0);
 
-	pids[0] = create_child(_metadata, &child_lock_holder, &locks);
+	pids[0] = create_child(&child_lock_holder, &locks);
 	ASSERT_NE(pids[0], -1);
 
 	/* Wait until the locker thread takes the look */
 	pthread_barrier_wait(&barrier);
 
 	for (i = 0; i < CHILD_NR; i++) {
-		pids[i+1] = create_child(_metadata, &child_wait_lock, &locks[i]);
+		pids[i+1] = create_child(&child_wait_lock, &locks[i]);
 		ASSERT_NE(pids[i+1], -1);
 	}
 
@@ -534,14 +500,10 @@ TEST(test_robust_list_multiple_elements)
 
 static int child_circular_list(void *arg)
 {
-	struct child_args *cargs = arg;
-	struct __test_metadata *_metadata = cargs->_metadata;
 	static struct lock_struct a, b, c;
 	struct robust_list_head head;
 	int ret;
 
-	free(cargs);
-
 	ret = set_list(&head);
 	ASSERT_EQ(ret, 0)
 		TH_LOG("set_list error");
@@ -568,7 +530,7 @@ TEST(test_circular_list)
 	int wstatus;
 	pid_t pid;
 
-	pid = create_child(_metadata, child_circular_list, NULL);
+	pid = create_child(child_circular_list, NULL);
 	ASSERT_NE(pid, -1);
 
 	wait(&wstatus);
diff --git a/tools/testing/selftests/futex/include/futex_thread.h b/tools/testing/selftests/futex/include/futex_thread.h
index a908829602646..ef2de9988519a 100644
--- a/tools/testing/selftests/futex/include/futex_thread.h
+++ b/tools/testing/selftests/futex/include/futex_thread.h
@@ -24,7 +24,7 @@ struct futex_thread {
 	int			retval;
 };
 
-static inline int __wait_for_thread(FILE *fp, struct __test_metadata *_metadata)
+static inline int __wait_for_thread(FILE *fp)
 {
 	unsigned int sleep_time_us = WAIT_FOR_THREAD_USECS / WAIT_THREAD_RETRIES;
 	char buf[80] = "";
@@ -55,9 +55,8 @@ static void *__futex_thread_fn(void *arg)
 /**
  * futex_wait_for_thread - Wait for the child thread to sleep in the futex context
  * @t:          Thread handle.
- * @_metadata:	Test metadata for TH_LOG() context
  */
-static inline int futex_wait_for_thread(struct futex_thread *t, struct __test_metadata *_metadata)
+static inline int futex_wait_for_thread(struct futex_thread *t)
 {
 	char fname[80];
 	FILE *fp;
@@ -74,7 +73,7 @@ static inline int futex_wait_for_thread(struct futex_thread *t, struct __test_me
 		return 0;
 	}
 
-	res = __wait_for_thread(fp, _metadata);
+	res = __wait_for_thread(fp);
 	fclose(fp);
 	return res;
 }

-- 
2.56.1.987.g2ec0ab4260-goog

