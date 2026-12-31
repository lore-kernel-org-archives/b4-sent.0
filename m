From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 31 Dec 2026 09:20:31 +0100
Subject: [PATCH 02/11] ceph: make the skip counter of __touch_cap() per CPU
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-ceph-scalability-v1-2-75fc86bb7c08@clyso.com>
References: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
In-Reply-To: <20261231-ceph-scalability-v1-0-75fc86bb7c08@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798705239; l=2022;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=w5R55PIdKfNjm3bs5NREOSHxFqXP7UpEaEox2jUjNc8=;
 b=ZCC7bsR7CpR5LYJjp9ZyVLvYVgstR43AjbBwyRMyQ1pFnJ8zMJTmLHwpaPauUnQORGAenAMAq
 KB1gkVEGuLLAK7cB4V1QuIda7WX9Mp6XwrcdjHGnBDTRCGnhS8cnZ8N
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__touch_cap() moves a cap to the end of the session's LRU only once in
256 calls, to keep s_cap_lock out of the way.  But the counter that
decides it is one static byte: every getattr, permission check and
directory lease check that finds its caps writes it, for all inodes of
all mounts, and so its cache line moves between all CPUs.

Count per CPU.

28 threads, latency in us, median of 5 runs, release kernel, cluster of
three OSDs and one MDS in the same VM; "before" has the patches up to the
previous one:

                    kops/s    p50   p90   p95   p99 p99.9 p99.99    max
stat         before    624   45.6  59.4  62.5  67.6  76.8    113    359
             after     681   43.0  57.3  60.4  65.5  73.7    120    423
stat, deep   before    571   49.2  62.5  66.6  74.8  85.0    109    477
             after     622   45.6  59.9  64.0  74.8  90.1    120    482

"stat" is of one file per thread, each in its own directory below a
common one, "deep" of files in one directory five levels down.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/caps.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)

diff --git a/fs/ceph/caps.c b/fs/ceph/caps.c
index ee1a6ec684aa..617047ad2aa9 100644
--- a/fs/ceph/caps.c
+++ b/fs/ceph/caps.c
@@ -962,14 +962,15 @@ int __ceph_caps_issued_other(struct ceph_inode_info *ci, struct ceph_cap *ocap)
  * Move a cap to the end of the LRU (oldest caps at list head, newest
  * at list tail).
  */
+static DEFINE_PER_CPU(u8, ceph_touch_skip);
+
 static void __touch_cap(struct ceph_inode_info *ci, struct ceph_cap *cap)
 {
 	struct inode *inode = &ci->netfs.inode;
 	struct ceph_mds_session *s = cap->session;
 	struct ceph_client *cl = s->s_mdsc->fsc->client;
-	static u8 skip_counter;
 
-	if (data_race(++skip_counter))
+	if (this_cpu_inc_return(ceph_touch_skip))
 		/* skip this call most of the time to reduce lock
 		 * contention; the LRU list is still accurate enough
 		 * for ceph_trim_caps()

-- 
2.53.0

