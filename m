From: Daejun Park <daejun7.park@samsung.com>
Subject: [PATCH 0/3] nfsd: two cases where a layout recall is given up too
 early
Date: Wed, 23 Dec 2026 18:24:04 +0900
Message-Id: <20261223-nfsd-layout-recall-lost-v1-0-8ba00d1a531e@samsung.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIADSTK2sC/x3MQQrDIBBA0avIrDvQKIjpVUoWomMyIFocUxJC7
 l7p8i3+v0CoMQm81AWNvixcy8D0UBA2X1ZCjsOgn9pOWhssSSJmf9a9Y6Pgc8ZcpaObQ7TOzcb
 6BKP+NEp8/M/v5b5/WVSHJmkAAAA=
To: Chuck Lever <cel@kernel.org>, Jeff Layton <jlayton@kernel.org>, 
 NeilBrown <neil@brown.name>, Olga Kornievskaia <okorniev@redhat.com>, 
 Dai Ngo <Dai.Ngo@oracle.com>, Tom Talpey <tom@talpey.com>
Cc: Christoph Hellwig <hch@lst.de>, linux-nfs@vger.kernel.org, 
 linux-kernel@vger.kernel.org, pdaejun@gmail.com, 
 Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798017844; l=1841;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=7uNZu06l6kFeuKPdcD83C1jpzH+wX4c+fpvTab7v/TU=;
 b=sC6S72ejB0gTaJ7NIfBQ6Gk3zAgFo7YKytaw+WyJm3QHsdYnrLssDaAYaly8U+vD50GiYMWZ5
 JBio9pTrC83CACuLJ63Ay1Ou9uuKoQ0Hc7EoyR2UzBDefjZt0XnDn76
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nfsd gives up a layout recall too early in two cases. Without a
backchannel it drops the layout, and the operation that waits frees
blocks the client still writes to (patch 2). After a lost reply it
fences a client that is alive (patch 3, which needs patch 2).

Conflicting operations now wait for a layout holder that cannot be
reached. In my tests a write took 103 seconds instead of 0.2 when the
holder was dead, and a LAYOUTGET took 182 seconds instead of going
through at once when it was alive without a backchannel.

Not fixed here:

- nfsd grants layouts to a client that has no backchannel.
- A layout is lost without a fence when CB_SEQUENCE fails, when the
  client is expired, and when the fence in nfsd4_cb_layout_done() fails.
- A layout recall that is sent but never answered has no time limit.
- A CB_RECALL that finds no backchannel is dropped, and nothing revokes
  its delegation then.

Tested with block layouts and O_DIRECT writers, which get no delegation,
on a KASAN and lockdep kernel.

This applies before or after patch 7 of Jeff's "nfsd: a pile of
bugfixes" v4. I will rebase my "nfsd: keep a layout whose recall
overtakes the LAYOUTGET reply" v2, which conflicts.

---
Daejun Park (3):
      nfsd: split two helpers out of the layout recall code
      nfsd: keep a layout whose recall has no backchannel to go out on
      nfsd: ask again when a layout recall gets NFS4ERR_RETRY_UNCACHED_REP

 fs/nfsd/nfs4callback.c |  15 ++++-
 fs/nfsd/nfs4layouts.c  | 163 +++++++++++++++++++++++++++++++++++--------------
 fs/nfsd/state.h        |  12 +++-
 3 files changed, 142 insertions(+), 48 deletions(-)
---
base-commit: eff2527c79d4b233fb7b57dcd499dcf2945a3f1c
change-id: 20261223-nfsd-layout-recall-lost-89cd688936af

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

