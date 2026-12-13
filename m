From: Slava Birin <slavabirin1@yandex.ru>
Date: Sun, 13 Dec 2026 01:54:49 +0100
Subject: [PATCH] jfs: validate nextindex and stbl[0] bounds for internal
 dtree nodes
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-jfs-check-internal-node-nextindex-v1-1-d79662f1961e@yandex.ru>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXNQQ7CIBBG4as0s3aSUtSFVzEuKPzYqWZqgBqSp
 ncXdflt3tsoIwkyXbqNEt6SZdEGc+jIT07vYAnNNPTD2QzG8hwz+wn+waIFSd2TdQlgRS2iAZW
 t70/ROTvGeKTWeSVEqb/H9fZ3XscZvnzDtO8fE2yLJIUAAAA=
X-Change-ID: 20261213-jfs-check-internal-node-nextindex-3c05faa3bff4
To: Dave Kleikamp <shaggy@kernel.org>
Cc: jfs-discussion@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 syzbot+2de68371153f0da8af8c@syzkaller.appspotmail.com, 
 Slava Birin <slavabirin1@yandex.ru>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797123289; l=2526;
 i=slavabirin1@yandex.ru; s=20261208; h=from:subject:message-id;
 bh=zZvGJ0EfYwEemGr0lqFWD0hfZlOb/HRFLrxiQ2Comuo=;
 b=KxiotWwc3xC6nNbcI/s+HePk+yLnoC5GyC5T867OFgotKZPhOdods02CEnjWsVB9qjqW+trm6
 +EiQS7OTlJKAZ3wd2xbABbatASpxv7JKWSmAPN2jt8w9oDkL+QDP3cV
X-Developer-Key: i=slavabirin1@yandex.ru; a=ed25519;
 pk=lCMJTKIqpFN0JekBqI0LyzjdOZEYZxVJ4VIx403ESMA=
X-Endpoint-Received: by B4 Relay for slavabirin1@yandex.ru/20261208 with auth_id=1794
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

check_dtroot() and check_dtpage() only validate stbl[0..nextindex-1].
When a corrupted non-leaf directory node has nextindex == 0, stbl[0] is
never checked. dtReadFirst() then checks only stbl[0] < 0 and indexes
p->slot[stbl[0]] out of bounds (e.g. past the 9-slot dtroot_t in
jfs_inode_info), triggering a KASAN slab-out-of-bounds read.

Reject non-leaf directory nodes with nextindex == 0 in check_dtroot()
and check_dtpage(), and check both nextindex and the upper bound of
stbl[0] in dtReadFirst().

Reported-by: syzbot+2de68371153f0da8af8c@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=2de68371153f0da8af8c
Signed-off-by: Slava Birin <slavabirin1@yandex.ru>
---
 fs/jfs/jfs_dtree.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/fs/jfs/jfs_dtree.c b/fs/jfs/jfs_dtree.c
index 8ce6e4458..7dc6a2e82 100644
--- a/fs/jfs/jfs_dtree.c
+++ b/fs/jfs/jfs_dtree.c
@@ -3061,6 +3061,7 @@ static int dtReadFirst(struct inode *ip, struct btstack * btstack)
 	int psize = 288;	/* initial in-line directory */
 	struct metapage *mp;
 	dtpage_t *p;
+	int maxslot;
 	s8 *stbl;
 	struct btframe *btsp;
 	pxd_t *xd;
@@ -3104,8 +3105,9 @@ static int dtReadFirst(struct inode *ip, struct btstack * btstack)
 
 		/* get the leftmost entry */
 		stbl = DT_GETSTBL(p);
+		maxslot = bn ? DTPAGEMAXSLOT : DTROOTMAXSLOT;
 
-		if (stbl[0] < 0) {
+		if (!p->header.nextindex || stbl[0] < 0 || stbl[0] >= maxslot) {
 			DT_PUTPAGE(mp);
 			jfs_error(ip->i_sb, "stbl[0] out of bound\n");
 			return -EIO;
@@ -4358,6 +4360,10 @@ bool check_dtroot(dtroot_t *p)
 		jfs_err("Bad nextindex:%d in dtroot\n", p->header.nextindex);
 		return false;
 	}
+	if (unlikely(!(p->header.flag & BT_LEAF) && !p->header.nextindex)) {
+		jfs_err("Empty internal dtroot\n");
+		return false;
+	}
 
 	/* Validate index validity of stbl array (8 elements)
 	 * Each entry in stbl is a slot index, with valid range: -1 (invalid)
@@ -4456,6 +4462,10 @@ bool check_dtpage(dtpage_t *p)
 				p->header.nextindex, stblsize);
 		return false;
 	}
+	if (unlikely(!(p->header.flag & BT_LEAF) && !p->header.nextindex)) {
+		jfs_err("Empty internal dtpage\n");
+		return false;
+	}
 
 	/* Validate stbl entries
 	 * Each entry is a slot index, valid range: -1 (invalid) or

---
base-commit: 651456dcd86b1c066076ab895490e8557e2dcf9e
change-id: 20261213-jfs-check-internal-node-nextindex-3c05faa3bff4

Best regards,
--  
Slava Birin <slavabirin1@yandex.ru>

