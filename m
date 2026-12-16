From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v3 0/4] ceph: don't block the monitor dispatch on s_mutex
 in check_new_map()
Date: Wed, 16 Dec 2026 09:36:50 +0100
Message-Id: <20261216-ceph-mdsmap-dispatch-stall-v3-0-d0769f2d0cb1@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43Nuw6CQBCF4VchWzuGWRDEyvcwFrvDrKzhFgaJh
 PDuAjZUxvJPTr4zKeHOs6hLMKmOBy++qZeIDoGiwtQPBp8vrXSoE9ThGYjbAqpcKtNC7qU1PRU
 gvSlLSDl2TPaUZNqqBWg7dv694bf7t+Vln0z9Kq6LwkvfdOP2PuC6++toQEAwGp0lZ1EbulI5S
 nOkplLr0aB3FOJPSkMIUWzCNIsyjI3bU/M8fwBBlV2tIQEAAA==
X-Change-ID: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797410233; l=2526;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=3n9+iYAhB30AwvTZ3FcdvBCdD4uh4NCM+VetqVZlV+A=;
 b=HvPNX1ZGf20inu9ZW0JMUKKbQh7+R7c7U4jaoGPikBYkYrqVqW2PGZgnbuwfnp/W9cyaJIN2+
 NRgUqhpQNaXAEGKtuI9txUI6yBbIS7FhY2VwaL4SMlSw0rVAH+oKDfS
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_new_map() takes s_mutex from the monitor client's dispatch; a
long s_mutex holder then stalls every monitor message, and the client
can miss the up:reconnect map and get blocklisted (tracker 84003).
Patch 4 moves that work to a per-session work.  Patch 1 lets it drop
messages from a connection closed for a reconnect.  Patches 2 and 3
fix older bugs found on the way; patch 2 is for stable.

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v3:
- Don't retry a reconnect with too many realms (-ENOSPC) on every tick
- Link to v2: https://patch.msgid.link/20261211-ceph-mdsmap-dispatch-stall-v2-0-34a0793914af@clyso.com

Changes in v2:
- Track an owed reconnect with a NEED_RECONNECT bit under mdsc->mutex
  instead of s_state, so a stale OPEN can't cancel it; drop messages
  received on the closed connection (patch 1) (Alex)
- Keep deferring the reconnect while the rank is in up:replay (Alex)
- Retry a failed reconnect build for maps that came in meanwhile, and
  from delayed_work() while the rank is in up:reconnect (Alex)
- Wake session caps with s_mutex held in the work (Alex)
- Clean up a stopped rank in the work; requests and cap exports to it
  wait until that is done
- Reconnect, rather than open, an export target in up:reconnect
- Don't let a REJECT in flight override a reconnect a newer map asked for
- Don't queue work once ceph_mdsc_destroy() starts; flush it at umount
- New patches 1-3
- Link to v1: https://patch.msgid.link/20261208-ceph-mdsmap-dispatch-stall-v1-1-a21fbcfb12ac@clyso.com

---
Xiubo Li (4):
      libceph: let a dispatcher tell whether its connection was closed since
      ceph: don't read the mdsmap without mdsc->mutex on an MDS peer reset
      ceph: don't bounce an async request back once it was submitted
      ceph: don't block the monitor dispatch on s_mutex in check_new_map()

 fs/ceph/caps.c                 |  46 ++-
 fs/ceph/file.c                 |   4 +-
 fs/ceph/mds_client.c           | 833 +++++++++++++++++++++++++++++++++++------
 fs/ceph/mds_client.h           |  32 ++
 fs/ceph/super.c                |  13 +-
 include/linux/ceph/messenger.h |  19 +
 net/ceph/messenger.c           |   2 +
 net/ceph/messenger_v1.c        |   1 +
 net/ceph/messenger_v2.c        |   1 +
 9 files changed, 836 insertions(+), 115 deletions(-)
---
base-commit: 27102e1331bc102fb241ecd79091024b605a566d
change-id: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

