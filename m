From: Dickson Wu <dickson.wu@certik.com>
Subject: [PATCH 6.6.y 0/2] NFS lock list traversal fix for 6.6.y
Date: Fri, 11 Dec 2026 20:35:34 +0000
Message-Id: <20261211-nfs-lock-66-v1-0-2814bee51922@certik.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJZeHGsC/02NwQ7CIBBEf6XZs1sLJlvjr5gegC4WbcCw1Wia/
 rugF4/zMvNmBeEcWODUrJD5GSSkWILaNeAmEy+MYSwZdKdJaaUwesE5uRsS4UGR74+WufM9lMU
 9sw+vr+0M1FL7huGH5WGv7JZqqkVrhNFmE91UkXAcl5RmrHz/9wDb9gEbGIVhogAAAA==
X-Change-ID: 20261211-nfs-lock-66-316f78bee0f7
To: stable@vger.kernel.org
Cc: Yang Erkun <yangerkun@huawei.com>, 
 Trond Myklebust <trond.myklebust@hammerspace.com>, 
 Anna Schumaker <anna@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 linux-nfs@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797021334; l=1815;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=Nu3xFiyeAcc8t9cIKlwL+uE9pSJNqOlTr0U9dMVs1mI=;
 b=4p9BYwRiyrk1V9iAtFRyWxG8i/Tw8pi93nhzL8ZZxSN2pt68ExvUnEQi7R0dGe4JYgGG+C0/r
 2UtK4sSmrLpCx69/cA2gUMfkIF8TGD/lJAomhUa+44hMrjxwZgC5Yjn
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This backports the fix for CVE-2026-72472 (nfs: use nfsi->rwsem to
protect traversal of the file lock list) to 6.6.y, together with the
prerequisite it depends on.

1. NFSv4: nfs4_do_open() is incorrectly triggering state recovery
   (0460253913e5), a clean cherry pick. It adds the session drain that
   the fix relies on before lock reclaim; 6.12.y and 6.18.y already
   have it.
2. The fix itself. The only difference from upstream is that 6.6.y
   still keeps the lock flags in file_lock::fl_flags.

Tested on v6.6.164 under QEMU/KVM with CONFIG_PROVE_LOCKING=y and a
loopback NFSv4.1 export: fcntl and flock contention from several
processes with blocking waiters, lock reclaim after an nfsd restart,
and 400 opens/closes across the restart pass on the base and patched
kernels, with no NFS or lockdep warnings. The race itself was not
reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

---
Trond Myklebust (1):
      NFSv4: nfs4_do_open() is incorrectly triggering state recovery

Yang Erkun (1):
      nfs: use nfsi->rwsem to protect traversal of the file lock list

 fs/nfs/delegation.c     | 13 ++++++++-----
 fs/nfs/nfs4_fs.h        |  1 -
 fs/nfs/nfs4proc.c       | 29 ++++++++++++-----------------
 fs/nfs/nfs4state.c      | 12 +++++++-----
 include/linux/nfs_xdr.h |  1 -
 5 files changed, 27 insertions(+), 29 deletions(-)
---
base-commit: 5988c32aec6c8c13172e7cbec889a6f68e1baf6c
change-id: 20261211-nfs-lock-66-316f78bee0f7

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

