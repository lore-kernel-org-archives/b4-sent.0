From: Jiri Vozar <jvozar@redhat.com>
Date: Thu, 17 Dec 2026 01:02:04 +0100
Subject: [PATCH] ipc: reduce false sharing between msgctl() and
 msgsnd()/msgrcv()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-ipc-false-sharing-v1-1-d08d73541dbb@redhat.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQrCMBAF0KsMf92BJItYcxVxEZNpOyKxZFSE0
 ruLunybt8GkqxgSbejyUtN7QyI/EMqS2yysFYkQXIg+uJF1LTzlmwnbkru2mX3Mh1DjWI/OYyC
 sXSZ9/87T+W97Xq5SHt8I+/4BGYuVj3UAAAA=
X-Change-ID: 20261208-ipc-false-sharing-16a72d68d901
To: Andrew Morton <akpm@linux-foundation.org>
Cc: Manfred Spraul <manfred@colorfullife.com>, 
 Davidlohr Bueso <dave@stgolabs.net>, Tejun Heo <tj@kernel.org>, 
 Herbert Xu <herbert@gondor.apana.org.au>, 
 kernel test robot <oliver.sang@intel.com>, oe-lkp@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Jiri Vozar <jvozar@redhat.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797465751; l=11042;
 i=jvozar@redhat.com; s=20261207; h=from:subject:message-id;
 bh=yJ6J+LNaJejI3jH98sIL48mUls31dxUW6HzIqtBBC3E=;
 b=IbFtCxQGaSfVU7kytj3wfOW9MOO2XFg3XSrvmN4i65PJsBK51btJqew8bx/018W/tWmA5iE8P
 i7RKjjYjmMiAFatbRug8fFfGP9QDQ6sGBk0dcepp7Lg7yAKKLWbVJui
X-Developer-Key: i=jvozar@redhat.com; a=ed25519;
 pk=v+MCIzQbSSr+ntm7wiaIzmDAHfCyf8N6qGJAOS4RalM=
X-Endpoint-Received: by B4 Relay for jvozar@redhat.com/20261207 with auth_id=1783
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two kernel test robot reports show large drops in stress-ng's msg
stressor (-17.7%, -29.1%), bisected to commits that do not touch
ipc [1][2]:
 - commit 21c38a3bd4ee ("cgroup/rstat: add cgroup_rstat_cpu_lock helpers and tracepoints")
 - commit 4fe985292709 ("rhashtable: Bounce deferred worker kick through irq_work")

The second one reproduces here (about -3%, see below), and the cause is
the layout of struct ipc_namespace. The first one was put down to code
alignment at the time and has not been re-tested here.

A stress-ng msg instance is a sender and a receiver process. The sender
calls msgctl() with IPC_STAT, IPC_SET, MSG_STAT_ANY, IPC_INFO and
MSG_INFO every 256 messages. With many instances, these calls keep
writing two kinds of fields:
 - ids[IPC_MSG_IDS].rwsem: count and owner, updated by down_read() in
   IPC_INFO/MSG_INFO and by down_write() in IPC_SET;
 - the percpu_msg_bytes/percpu_msg_hdrs spinlocks, which MSG_INFO takes
   in percpu_counter_sum().

msgsnd() and msgrcv() read fields next to them:
 - ids[IPC_MSG_IDS].ipcs_idr, in ipc_obtain_object_check() -> idr_find();
 - the ->counters pointers of the two percpu counters, and in msgsnd()
   (and msgrcv() with MSG_COPY) msg_ctlmax.

Since commit c0aac5975baf ("ns: pad refcount") struct ipc_namespace is
cache line aligned, so the split between written and read fields is set
by the sizes of the fields before them: struct rw_semaphore, struct idr
and struct rhashtable (ids[0].key_ht comes before ids[1]). On 64-bit,
the rhashtable commit above adds a 32-byte struct irq_work to struct
rhashtable, which grows from 128 to 160 bytes here. This moves the msg
ids and the msg counters by 32 bytes relative to the cache line
boundaries. pahole on the builds below shows that
ids[IPC_MSG_IDS].rwsem.owner then shares a line with the ipcs_idr root
pointer, and that a msgsnd() that queues its message reads two percpu
counter lock lines instead of one. The profiles in [2] fit this: the
time moves into idr_find() (called from ipc_obtain_object_check()) and
the percpu_counter_sum() spinlock.

Start ipcs_idr and the msg percpu counters on cache line boundaries.
Whatever the sizes of the fields before them, this keeps the rwsem off
the line of the idr root pointer and keeps msg_ctlmax off the counter
lock lines. It also keeps both counter spinlocks on one line, as long as
struct percpu_counter is smaller than a cache line. It does not remove
all sharing: a percpu_counter holds its lock and its ->counters pointer
in one struct (40 bytes here), so msgsnd() and msgrcv() still read a
line that MSG_INFO writes. The parent of the rhashtable commit had this
separation by chance, apart from msg_ctlmax, which shared the lock line
there. The sem and shm ids use the same struct ipc_ids and get the same
rwsem/idr separation; in v7.4-rc6 the sem rwsem count and owner share a
line with the sem idr root pointer (the shm ones happen not to).

This matters for workloads that call MSG_INFO/IPC_INFO often, such as
stress-ng. Commit 72d1e611082e ("ipc/msg: mitigate the lock contention
with percpu counter") made the counters percpu on the premise that these
calls are infrequent. The patch does not change what MSG_INFO does: it
still takes the rwsem and both counter locks.

No functional change. The cost is padding: with the configuration below,
struct ipc_ids grows from 240 to 320 bytes and struct ipc_namespace from
1536 to 1792 bytes. Namespaces created by create_ipc_ns() stay in the
2k kmalloc cache; init_ipc_ns grows by 256 bytes. With 128- or 256-byte
cache lines the padding is larger, and the struct likely moves to the
4k kmalloc cache (estimated, not built).

Results on a 2-socket AMD EPYC 7702 (256 CPUs), RHEL 9 config +
olddefconfig, stress-ng V0.21.03:
  stress-ng --msg 128 --oomable --metrics-brief --no-rand-seed -t 23
"rhashtable" is the commit above, "parent" is its parent. bogo-ops/s is
the median of 5 runs, averaged over 2 boots per kernel, booted in ABBA
order; ctxsw/s (the system-wide context switch rate) is averaged the
same way:

  tree                   without patch       with patch
                         ops/s     ctxsw/s   ops/s     ctxsw/s  change
  parent                 13.370M   614k      13.425M   544k     +0.4%
  rhashtable             12.975M   659k      13.480M   559k     +3.9%
  v7.4-rc6               12.915M   707k      13.535M   593k     +4.8%

Without the patch, the rhashtable commit costs 3.0% on this machine (the
robot measured 29.1% on an Emerald Rapids machine with 256 CPUs). With
the patch, the three trees are within 1% of each other. The parent's
throughput moves by only +0.4%, but its context switch rate drops by
11%. For the msg fields the parent row isolates the counter alignment,
because its rwsem and idr root pointer were already on separate lines.

On a 5.14-based distribution kernel, moving a 32-byte pad from the end
to the start of struct ipc_namespace (init_ipc_ns pinned to 64-byte
alignment in both builds, same source otherwise) reproduces the same
split: 12.6M vs 12.2M bogo-ops/s, and 253k vs 353k ctxsw/s. With this
patch, both layouts give 12.6M. Aligning only the counters is not
enough: with the shifted layout it gave 11.95M, below the 12.23M of the
unpatched shifted layout.

Each alignment on its own was measured on v7.4-rc6 on a 2-socket AMD
EPYC 7542 (128 CPUs), with the same config, command and method as
above. Here the 128 instances are one per CPU, as in the robot's runs;
on the 7702 there is one per two CPUs. "change" is against the first
row:

  aligned                 ops/s     ctxsw/s  change
  nothing                 10.855M   477k
  ipcs_idr and counters   12.100M   410k     +11.5%
  ipcs_idr only           12.050M   430k     +11.0%
  counters only           10.955M   451k     +0.9%

On this machine the ipcs_idr alignment gives most of the gain. The
counter alignment moves throughput by less than 1% (+0.9% alone, +0.4%
on top of ipcs_idr), which is close to the boot-to-boot spread (up to
0.3% here, 0.7% on the 7702). In both comparisons it lowers the context
switch rate by about 5% (boot-to-boot spread up to 3%); the parent row
above shows the same direction (11%, spread up to 7% there). On 5.14
the counters alone were below the unpatched kernel and here they are
slightly above it; in neither test do they come near the gain of the
whole patch. The whole patch gains more here than on the 7702 (+11.5%
against +4.8%); whether that comes from the load or from the machine
was not tested.

The rhashtable commit is correct, it only moved the fields. The Fixes:
tag marks where the regression in [2] became visible (v7.1).

The analysis, the measurements, the patch and this changelog were
prepared with an AI coding assistant (Claude Code, Claude Opus 5.5).

[1] https://lore.kernel.org/oe-lkp/202407241523.14878db1-oliver.sang@intel.com
[2] https://lore.kernel.org/oe-lkp/202605211540.d9ef9555-lkp@intel.com

Fixes: 4fe985292709 ("rhashtable: Bounce deferred worker kick through irq_work")
Reported-by: kernel test robot <oliver.sang@intel.com>
Closes: https://lore.kernel.org/oe-lkp/202605211540.d9ef9555-lkp@intel.com
Co-authored-by: Claude Opus 5.5 <noreply@anthropic.com>
Signed-off-by: Jiri Vozar <jvozar@redhat.com>
---
An alternative is to reorder the fields instead of padding them. That
costs no memory, but any later change to the size of a field before them
(struct rw_semaphore, struct idr, struct rhashtable) can bring the
sharing back. Happy to switch if that is preferred. Making MSG_INFO
cheaper (fewer writes to the rwsem and the counter locks) would also
help, but changes behaviour, so I kept this to layout only.

The counter alignment costs 64 of the 256 bytes and gives less than 1%
of throughput in the per-alignment table. I kept it for the context
switch rate, and because with only ipcs_idr aligned the counters stay
in the layout where the two locks are on different lines and msg_ctlmax
is on the first of them. Happy to drop it or to split it out.

Not tested:
 - arm64 or other architectures; only x86_64 (AMD EPYC 7702 and 7542)
   was run;
 - the struct size with 128- or 256-byte cache lines (estimated only);
 - the robot's machines and kconfig;
 - the first report [1] (cgroup/rstat commit);
 - each alignment on its own on the 7702, or on the parent and
   rhashtable trees (it was measured only on v7.4-rc6 on the 7542,
   which ran no other tree);
 - instance counts other than 128, which is one per CPU on the 7542 and
   one per two CPUs on the 7702 (the robot ran 256, one per CPU);
 - workloads other than stress-ng msg;
 - a CONFIG_SMP=n build.
If it helps, I can ask the robot to test the patch on its setup.

The two comments in the header were added after the measurements; the
code and the layout are the same as in the measured builds.

The analysis, the measurements, the patch and the changelog were
prepared with an AI coding assistant (Claude Code, Claude Opus 5.5).
The prompts asked it to find why the stress-ng msg result swings between
our distribution kernel builds, to prove the cause with kernels that
differ only in the field layout, to test a fix, and then to reproduce
the robot's report and the fix on upstream. It ran the builds, pahole
and the stress-ng runs on the test machines, and drafted the patch and
the changelog. I have reviewed the change and the changelog.
---
 include/linux/ipc_namespace.h | 13 +++++++++++--
 1 file changed, 11 insertions(+), 2 deletions(-)

diff --git a/include/linux/ipc_namespace.h b/include/linux/ipc_namespace.h
index 12faca29bbb9c..3338a4d964132 100644
--- a/include/linux/ipc_namespace.h
+++ b/include/linux/ipc_namespace.h
@@ -12,6 +12,7 @@
 #include <linux/rhashtable-types.h>
 #include <linux/sysctl.h>
 #include <linux/percpu_counter.h>
+#include <linux/cache.h>
 
 struct user_namespace;
 
@@ -19,7 +20,11 @@ struct ipc_ids {
 	int in_use;
 	unsigned short seq;
 	struct rw_semaphore rwsem;
-	struct idr ipcs_idr;
+	/*
+	 * ipc_obtain_object_*() reads the idr root without the rwsem. Keep
+	 * it off the cache line of the rwsem, which get and ctl calls write.
+	 */
+	struct idr ipcs_idr ____cacheline_aligned_in_smp;
 	int max_idx;
 	int last_idx;	/* For wrap around detection */
 #ifdef CONFIG_CHECKPOINT_RESTORE
@@ -37,7 +42,11 @@ struct ipc_namespace {
 	unsigned int	msg_ctlmax;
 	unsigned int	msg_ctlmnb;
 	unsigned int	msg_ctlmni;
-	struct percpu_counter percpu_msg_bytes;
+	/*
+	 * msgctl(MSG_INFO) takes the locks of both counters. Keep msg_ctlmax,
+	 * which msgsnd() reads, off their cache line.
+	 */
+	struct percpu_counter percpu_msg_bytes ____cacheline_aligned_in_smp;
 	struct percpu_counter percpu_msg_hdrs;
 
 	size_t		shm_ctlmax;

---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261208-ipc-false-sharing-16a72d68d901

Best regards,
--  
Jiri Vozar <jvozar@redhat.com>

