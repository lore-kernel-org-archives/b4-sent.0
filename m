From: Xiubo Li <xiubo.li@clyso.com>
Subject: [PATCH v2 0/4] ceph: tell the MDS when a closed file no longer
 wants Fr or Fw
Date: Tue, 08 Dec 2026 09:29:00 +0100
Message-Id: <20261208-ceph-drop-stale-wanted-v2-0-b18e1efea946@clyso.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBBGr0Jm7Rha/ior72FYlDJIDVLSqSgh3
 F3AA7h8yfvetwCTt8RQRgt4mixbN2wgTxGYTg93QttsDDKWuRCyQENjh413I3LQPeFbD4EaTFN
 dm5hUUkgF23j01NrPEb5VP+ZX/SAT9tpudJaD8/PxPInd+3syCYyxyBOlpMouJmuvpp/ZnY17Q
 rWu6xcG1KEhzgAAAA==
X-Change-ID: 20261127-ceph-drop-stale-wanted-44abc0e83728
To: Ilya Dryomov <idryomov@gmail.com>, Alex Markuze <amarkuze@redhat.com>, 
 Viacheslav Dubeyko <slava@dubeyko.com>
Cc: ceph-devel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Xiubo Li <xiubo.li@clyso.com>, 
 =?utf-8?q?PATRICK_B=C3=89GOU?= <patrick.begou@univ-grenoble-alpes.fr>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796718549; l=3170;
 i=xiubo.li@clyso.com; s=20260625; h=from:subject:message-id;
 bh=t1yJzENw1WkbuLCC0+5UAm4LlFvxhq6bUaf5/JkKPKk=;
 b=+pEz4p+XoeyCBp4551HEoFA5KzSZ0GkIk+YuI/L4eU0n9DqN62o0jNlw3OO8UOWhAeDmSK7IP
 aq/unzw0SqmBMjE2lOPXcx96y5FKbgEHMe4FVMZD3BuVZhw0J70Gxsv
X-Developer-Key: i=xiubo.li@clyso.com; a=ed25519;
 pk=V3NGr0AgAopiUhaLY51ipBkLN5LlcLhjOEfLEq1RoZ8=
X-Endpoint-Received: by B4 Relay for xiubo.li@clyso.com/20260625 with auth_id=840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A single "tail" of a log file from one client can make the writer of
that file on another client over 1000 times slower, for as long as the
reader keeps the inode cached.  This was reported on ceph-users: a
simulation that runs in 38 s took about 15 minutes after one "tail" of
its log from the cluster front end.

After a file opened for reading is closed, we often keep the inode with
only Fr and shared caps issued.  These are all caps we retain, and since
commit fdac94fab799 ("ceph: skip updating 'wanted' caps if caps are
already issued") nothing tells the MDS that we no longer want Fr.  The
MDS counts us as a user of the file, chooses no loner, and keeps the
filelock in MIX; the writer has no Fb and every write() goes to the
OSDs synchronously.  Nothing in MIX revokes our Fr, so it never ends
until the inode is dropped.

Patch 3 sends the cap message when the MDS still has Fr or a write
cap in the 'wanted' mask of a regular file we no longer want and whose
Fc we don't hold.  Patch 4 checks such a closed file at
caps_wanted_delay_min, like a closed file holding write caps, instead
of at caps_wanted_delay_max.  The writer is back to full speed 60 s
after the "tail" with patch 3, and about 10 s after it with both.

Patches 1 and 2 fix two older problems that patch 3 makes easier to
hit, found by Alex in review of v1: an older cap message lowering
'wanted' could override a newer one queued before it, and a cap
message that failed to allocate was never sent again.

The same bug is in libcephfs; its fix and a qa test that fails on both
clients without the fixes are in a ceph pull request.

Link: https://tracker.ceph.com/issues/83627
---
Changes in v2:
- New patch 1: queue the cap messages of an inode one at a time and
  send the latest 'wanted', so an older message no longer overrides a
  newer one; hold a session reference while sending (Alex).
- New patch 2: force a cap message after failing to allocate one, as
  the requeued check found nothing to send, and run that check at the
  next run of the delayed work instead of after 60 s (Alex).
- Patch 3: skip caps holding Fc; the revoke of Fc tells the MDS what
  we want, and reading 2000 files cold no longer sends 2000 more cap
  messages.  Move the test into mds_wants_unused_file_caps().
- Patch 4: queue the early check only for the files patch 3 sends a
  message for, using the same helper.
- Link to v1: https://patch.msgid.link/20261127-ceph-drop-stale-wanted-v1-0-763882859c5f@clyso.com

---
Xiubo Li (4):
      ceph: don't let an older cap message lower 'wanted' after a newer one
      ceph: send a cap message again after failing to allocate one
      ceph: tell the MDS when a closed file no longer wants Fr or Fw
      ceph: check the caps of a closed file the MDS thinks we read sooner

 fs/ceph/caps.c  | 90 +++++++++++++++++++++++++++++++++++++++++++++++++++++----
 fs/ceph/super.h |  8 +++--
 2 files changed, 90 insertions(+), 8 deletions(-)
---
base-commit: 3f90412e989cb381d4bf96260468f5c7b2d08655
change-id: 20261127-ceph-drop-stale-wanted-44abc0e83728

Best regards,
--  
Xiubo Li <xiubo.li@clyso.com>

