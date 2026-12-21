From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v4 0/9] ceph: don't block the monitor dispatch on s_mutex
 in check_new_map()
Date: Mon, 21 Dec 2026 08:31:12 +0100
Message-Id: <20261221-ceph-mdsmap-dispatch-stall-v4-0-6c17ad3aa2de@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/43NQW6DMBCF4atEXncqz0ChZJV7RFnY43FxBQExB
 CWKuHsh3aAsoix/6el7d6MyJFGz393NIFPS1J2XyD92hmt3/hFIYWlDlgok+w0sfQ1t0Nb1EJL
 2buQadHRNA6XkUdh/FRV5swD9IDFdH/jx9N968b/C4yquizrp2A23x/uE6+6towkBwRFGz9EjO
 T5wc9Puk7vWrEcTbSjElxSBhSx3tqyyCnMXn6lsSxUvqWyhgi2LKlKw7HFLzfP8B1XhvABsAQA
 A
X-Change-ID: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xiubo Li <xiubo.li@clyso.com>, stable@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797838295; l=5500;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=Kcpyiv8kSzodXtCbqgE8vTOUzF2OMmRuCl39d3q0TAM=;
 b=VRYpoqGxmtC7E0bLQ99RxdYlQDfXqWvyrWj5+RIWMKVLtCw8nDjrld2yZpfKNnYhWyHwkz8D7
 JBs5f56jcdgCiVzhU1OHtEzFMTei0U8y43FyN/1WfotIAjg6bFFhaio
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_new_map() takes s_mutex from the monitor client's dispatch; a
long s_mutex holder then stalls every monitor message, and the client
can miss the up:reconnect map and get blocklisted (tracker 84003).
Patch 4 moves that work to a per-session work.  Patch 1 lets it drop
messages from a connection closed for a reconnect.  Patches 2, 3 and
5-9 fix older bugs found on the way; patch 2 is for stable.  Patches
5-9 are about a session that is left waiting for a reconnect or an
open that will never be sent: a reconnect that fails once the rank is
past up:reconnect is retried (5), or the session is closed when the
failure would only repeat (7), an open that can't be built leaves the
session NEW (6), a forced close drops a session whose connection a
move closed (8), and a reconnect after a peer reset that can't be
built is handled like one after a move (9).

Signed-off-by: Xiubo Li <xiubo.li@clyso.com>
---
Changes in v4:
- Keep NEED_RECONNECT set after a failed reconnect build, so that a
  change of the rank's state still retries it; track failures other
  than -ENOMEM with a separate bit and retry them only then (Alex)
- Retry a reconnect short of memory from delayed_work() while the rank
  is in up:reconnect, until three attempts have failed: every attempt
  resends the unsafe requests and cap flushes, which keeps the MDS there
- Count a failure to allocate the reconnect message the same way, and
  retry an export target's reconnect after one from delayed_work().
  Such a failure forgets an earlier one that would fail again, so that
  the retries go on
- Only open a cap export's target, also when our map has the rank in
  up:reconnect: the map may be old, and an active daemon denies the
  reconnect and closes the session with the exported caps.  Reconnect
  an export target only from a map that shows it in up:reconnect
- Open a session left NEW by a failed export target reconnect once the
  rank is past up:reconnect, with or without caps
- Neither apply nor leak the cap_auths of an OPEN that is ignored
  because a reconnect is owed
- Clear an owed reconnect on a forced close (umount -f,
  recover_session=clean), so that the OPEN of the reopened session is
  not ignored
- Patch 3: fail a submitted async create whose session went away with
  -EIO rather than send it again on a new session: the MDS may have
  handed its delegated inode number out again meanwhile, and a tentacle
  MDS asserts when it gets it from another session
- New patch 5: retry an owed reconnect once the rank is past
  up:reconnect
- New patch 6: don't leave a session in OPENING when its open can't be
  built
- New patch 7: close the session when a reconnect past up:reconnect
  can't be built
- New patch 8: drop a session on a forced close when a reconnect is
  owed
- New patch 9: retry a reconnect after a peer reset that can't be
  built
- Rebase onto the current testing branch
- Link to v3: https://patch.msgid.link/20261216-ceph-mdsmap-dispatch-stall-v3-0-d0769f2d0cb1@clyso.com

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
Xiubo Li (9):
      libceph: let a dispatcher tell whether its connection was closed since
      ceph: don't read the mdsmap without mdsc->mutex on an MDS peer reset
      ceph: don't bounce an async request back once it was submitted
      ceph: don't block the monitor dispatch on s_mutex in check_new_map()
      ceph: retry an owed reconnect once the rank is past up:reconnect
      ceph: don't leave a session in OPENING when its open can't be built
      ceph: close the session when a reconnect past up:reconnect can't be built
      ceph: drop a session on a forced close when a reconnect is owed
      ceph: retry a reconnect after a peer reset that can't be built

 fs/ceph/caps.c                 |   46 +-
 fs/ceph/file.c                 |    4 +-
 fs/ceph/mds_client.c           | 1050 +++++++++++++++++++++++++++++++++++-----
 fs/ceph/mds_client.h           |   52 ++
 fs/ceph/super.c                |   13 +-
 include/linux/ceph/messenger.h |   19 +
 net/ceph/messenger.c           |    2 +
 net/ceph/messenger_v1.c        |    1 +
 net/ceph/messenger_v2.c        |    1 +
 9 files changed, 1067 insertions(+), 121 deletions(-)
---
base-commit: 52117d176e394dade7c2ef9d39db3d623f0d92cc
change-id: 20261208-ceph-mdsmap-dispatch-stall-7e4fecb5692b

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

