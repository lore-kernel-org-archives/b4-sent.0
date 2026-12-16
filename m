From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH 0/2] ceph: two MDS reconnect fixes
Date: Wed, 16 Dec 2026 09:42:50 +0100
Message-Id: <20261216-wip-mdsmap-reconnect-fixes-v1-0-5b3f8291a6af@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/z2N3U7DMAyFX6XKNUZJuqa0mhDvgXbhOC4N6k+Iu
 wGa9u5kG3DnTz7nfGclnCOL6quzynyKEtelgHmoFI24vDHEUFhZbZ2xxsFnTDAHmTFBZlqXhWm
 DIX6xgEEaNJoGn5BUGUiZb4/Sfz3cWY7+vRSui7+JzB/HYt3uMTWzCN6sfbX/lxKn8c8aoiTca
 ATZcJrgVIOGoFvXDTZo8uaFpm9ZH2mdn68Kj8JQYI5bX9nWaMumro2ncg3e7gxTaDvdFdx5pxt
 snAvqcLn8AE3a294bAQAA
X-Change-ID: 20261216-wip-mdsmap-reconnect-fixes-1acf0a15a8ac
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410582; l=1953;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=fjmNuSo2thJFPlHfo0Gp3m5PWiArEEL0DQpAjpzT6sc=;
 b=LTy/jUq9/Op95UGRx0t7FStJnwYThQi61R6eaWfz5AowpK6jsXapzhazVUT72BQklUH7+yU1U
 QOH1+H1tyMiD5HLY6t+KuMpP/hFm9wHABdaCpROhE+V5oy4KEsgkmes
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two problems Alex found in the review of "ceph: don't block the monitor
dispatch on s_mutex in check_new_map()" [1].  Both are there without
that series as well (reproduced on the tree before it), but the fixes
build on it: they use its per-session recovery work, its bits for an
owed reconnect and ceph_con_dispatch_stale().  So this applies on top
of v3 of that series.

Patch 1 retries an export target's reconnect until it is sent.  When
building it failed, nothing retried it before the MDS gave up on the
client and blocklisted it.

Patch 2 makes the reconnect wait for a message of the old connection
that is still being handled.  A reply could add caps from the old MDS
daemon after the reconnect had reported the client's caps to the new
one, which then didn't know them.

Both were tested on a KASAN + lockdep kernel against a vstart cluster,
with test-only delays and allocation failures; the results are in the
patches.

[1] https://lore.kernel.org/ceph-devel/20261215134443.3658249-1-amarkuze@redhat.com/

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Xiubo Li (2):
      ceph: retry an export target's reconnect until it is sent
      ceph: don't reconnect while a message of the old connection is handled

 fs/ceph/mds_client.c | 176 ++++++++++++++++++++++++++++++++++++++++++---------
 fs/ceph/mds_client.h |  29 ++++++++-
 2 files changed, 173 insertions(+), 32 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261216-wip-mdsmap-reconnect-fixes-1acf0a15a8ac
prerequisite-message-id: <20261216-ceph-mdsmap-dispatch-stall-v3-0-d0769f2d0cb1@clyso.com>
prerequisite-patch-id: 7f76efd92758618bfef06eb64afb10b5a132c1b1
prerequisite-patch-id: c3fad466a7a1c41ae5bde42cd863c32c95e5c593
prerequisite-patch-id: 7394aa796be15ae3ba1f3b5e80dba18f79d1e7ea
prerequisite-patch-id: 58f43125552fe844f74ce9d4d64a9b0a8054c007

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

