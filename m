From: Xiubo Li <xiubo.li@clyso.com>
Date: Thu, 10 Dec 2026 08:27:26 +0100
Subject: [PATCH v3 1/3] ceph: stop writepages once nr_to_write is used up
 again
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-ceph-mmap-no-overwrite-v3-1-260336a2ba7d@clyso.com>
References: <20261210-ceph-mmap-no-overwrite-v3-0-260336a2ba7d@clyso.com>
In-Reply-To: <20261210-ceph-mmap-no-overwrite-v3-0-260336a2ba7d@clyso.com>
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796887648; l=2014;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=86ydf6pKFgU5BD1mPwQRpo/xXbb/vNv8BA+ifYsB+vs=;
 b=Ds2HAzSdGdB7Pv4fOByUu87LmSGn3RmE92JS1HqdISSu6YC3dABGQ/xr35hj38UeNY/0KY1gA
 2m7ZwDVBpFgCNbJzIcBYRnPje7dWcZ4+1YWnOjLeKkVz7Q48NYmt7uV
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

has_writeback_done() has returned "done && index > end" since writepages
was split into helpers, while the loop it replaced ran on "!done &&
index <= end".  So setting ->done when wbc->nr_to_write is used up no
longer stops a WB_SYNC_NONE writeback: it goes on to the end of the
range, whatever chunk the flusher asked for, and holds up the
writeback of the other inodes of the bdi meanwhile.

Stop when either holds, as before.

Seen with the next patches of this series, whose writeback of folios
stored to through a mapping in MIX is per object: B dirties one byte in
each page of a 64 MiB file through a mapping while C has it open for
writing, and the flusher writes it back (KASAN + lockdep kernel,
writeback_single_inode trace events):

  |                  | Calls | Asked/call | Written/call |
  |------------------|-------|------------|--------------|
  | Without this fix |     1 |      13312 |        16384 |
  | With it          |    16 |       1024 |   about 1054 |

(Calls of ->writepages; pages asked for in wbc->nr_to_write and written
per call.  The chunk asked for is the flusher's, from its bandwidth
estimate.)

Plain writeback sends up to wsize per request and stops after such a
request anyway, so there one call wrote about 25K pages with or without
the fix, for a 256 MiB file and 13312 pages asked.

Fixes: ce80b76dd327 ("ceph: introduce ceph_process_folio_batch() method")
Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
 fs/ceph/addr.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/ceph/addr.c b/fs/ceph/addr.c
index de3431f28ba9..7c367f79782b 100644
--- a/fs/ceph/addr.c
+++ b/fs/ceph/addr.c
@@ -1474,7 +1474,7 @@ int ceph_define_writeback_range(struct address_space *mapping,
 static inline
 bool has_writeback_done(struct ceph_writeback_ctl *ceph_wbc)
 {
-	return ceph_wbc->done && ceph_wbc->index > ceph_wbc->end;
+	return ceph_wbc->done || ceph_wbc->index > ceph_wbc->end;
 }
 
 static inline

-- 
2.53.0

