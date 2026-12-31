From: James Sawyer <james@jamessawyer.co.uk>
Date: Thu, 31 Dec 2026 09:10:46 +0000
Subject: [PATCH] xfs: bounce direct reads up front if XFS can't verify the
 data
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-xfs-dio-stable-read-v1-1-fea62373059d@jamessawyer.co.uk>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCQAxG4auUrA2Y0Qp6FXEx0/lTI9LKpEqh9
 O6Odvkt3lvIUQxOl2ahgo+5jUOF7Brq7nHowZarKezDScJBeFbnbCP7FNMTXBAzi4ie0baq6Ui
 1fBWozf/r9bbZ3+mBbvqtaF2/k8zzNHcAAAA=
X-Change-ID: 20261231-xfs-dio-stable-read-111f9e55ffb4
To: Carlos Maiolino <cem@kernel.org>
Cc: Christoph Hellwig <hch@lst.de>, "Darrick J. Wong" <djwong@kernel.org>, 
 linux-xfs@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, James Sawyer <james@jamessawyer.co.uk>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798708259; l=3576;
 i=james@jamessawyer.co.uk; s=20261203; h=from:subject:message-id;
 bh=gX5+2XeHyDQnSMfzrad35H5GbRwA4y/SsBHLajHJTX8=;
 b=1hDu2c5gkC89KcJC0IaMn+yLtwNn3q8Rifxv4WTLmwVsaRXPbbJH6Efvfjbo3+dkKjaEBU3uz
 9Ia4a/WpsE0B1dnfIZAKDxvOpihhgkV/KNQ65Nt2qTfjuheO3AQDJk6
X-Developer-Key: i=james@jamessawyer.co.uk; a=ed25519;
 pk=97d0xHacZOmlJXs5Pj8Vv8mVWW2CBNhqBLMVT3VQjis=
X-Endpoint-Received: by B4 Relay for james@jamessawyer.co.uk/20261203 with auth_id=1733
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Lazy read bounce buffering reads straight into the user buffer and
retries through a bounce buffer if the checksum doesn't match.  That only
works if XFS verifies the checksum itself.  Other devices that require
stable pages verify it below the file system, so XFS only sees an I/O
error and never retries.

Software iSCSI with data digests is one of them: it calculates the digest
over the destination pages after the copy.  If the application modifies
the buffer in the meantime, the digest doesn't match, and the initiator
drops the connection and logs in again.  An unprivileged user who can
read a file on the file system can keep doing that and stall I/O for
everybody else on the disk.  The csum/read_bounce attribute can't be used
to work around it, as it is refused for these devices.

With an LIO target on loopback and CRC32C data digests, an unprivileged
process doing O_DIRECT reads while writing to its buffer and another
process doing 4k write + fsync, for 12 seconds:

                    connection errors  reads        write + fsync
  v7.3                      0          no errors    4388
  v7.4                     12          all -EIO     2
  v7.4 + this patch         0          no errors    3557

Without the digest, v7.4 has no errors either.

Before lazy bouncing was added, XFS always bounced direct reads on
devices that require stable pages.  Go back to that if XFS doesn't verify
the checksum itself.

Fixes: a9a7b9e8686d ("xfs: add support for lazy direct read bounce buffering")
Cc: stable@vger.kernel.org # v7.4
Assisted-by: Claude:claude-opus-5-6
Signed-off-by: James Sawyer <james@jamessawyer.co.uk>
---
The numbers are from v7.4 with only xfs.ko replaced.  The version for
current mainline is compile-tested.  Not tested: a device with
protection information, and xfstests.
---
 fs/xfs/xfs_ioend.c | 27 +++++++++++++++++++++++++--
 1 file changed, 25 insertions(+), 2 deletions(-)

diff --git a/fs/xfs/xfs_ioend.c b/fs/xfs/xfs_ioend.c
index 900e9593e32d..22aef5f448b3 100644
--- a/fs/xfs/xfs_ioend.c
+++ b/fs/xfs/xfs_ioend.c
@@ -120,6 +120,30 @@ xfs_end_io_read(
 	iomap_finish_ioends(ioend, error);
 }
 
+/*
+ * Direct reads only use ioends if the device requires stable pages.  Lazy mode
+ * depends on XFS verifying the checksum itself, so that it can retry the read.
+ * If the driver or device verifies it instead, e.g. iSCSI with data digests, a
+ * modified buffer results in an I/O error, so bounce those reads up front.
+ */
+static bool
+xfs_need_read_bounce(
+	struct xfs_mount	*mp,
+	struct iomap_ioend	*ioend)
+{
+	if (!(ioend->io_flags & IOMAP_IOEND_DIRECT))
+		return false;
+
+	switch (READ_ONCE(mp->m_read_bounce)) {
+	case XFS_READ_BOUNCE_ALWAYS:
+		return true;
+	case XFS_READ_BOUNCE_LAZY:
+		return !(ioend->io_flags & IOMAP_IOEND_INTEGRITY);
+	default:
+		return false;
+	}
+}
+
 void
 xfs_ioend_submit_read(
 	struct inode		*inode,
@@ -128,8 +152,7 @@ xfs_ioend_submit_read(
 	struct xfs_inode	*ip = XFS_I(inode);
 	struct iomap_ioend	*ioend = iomap_ioend_from_bio(bio);
 
-	if ((ioend->io_flags & IOMAP_IOEND_DIRECT) &&
-	    READ_ONCE(ip->i_mount->m_read_bounce) == XFS_READ_BOUNCE_ALWAYS) {
+	if (xfs_need_read_bounce(ip->i_mount, ioend)) {
 		iomap_bounce_read(ioend, bdev_logical_block_size(bio->bi_bdev),
 				xfs_bounce_submit_ioend);
 		return;

---
base-commit: 19a5241d15ae20c422520e241d77c6bf4ce1f675
change-id: 20261231-xfs-dio-stable-read-111f9e55ffb4

Best regards,
--  
James Sawyer <james@jamessawyer.co.uk>

