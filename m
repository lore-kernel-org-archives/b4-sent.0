From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 13:30:03 +0100
Subject: [PATCH v3 2/3] fs/ntfs3: reject a first attribute segment that
 does not start at vcn 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs3-extent-checks-v3-2-8e0b50817fc2@proton.me>
References: <20261222-b4-ntfs3-extent-checks-v3-0-8e0b50817fc2@proton.me>
In-Reply-To: <20261222-b4-ntfs3-extent-checks-v3-0-8e0b50817fc2@proton.me>
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=3515;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=+3T66iqa/kioPhsFfTZx3DZVh9mkmSB3QgF5FNbPNDI=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmytXE+pLt4NW+sTHtksUDvyavKyplzX3cZTOl5bJN/2X
 x5kq3W0o5SFQYyLQVZMkaXj/40Qn5Bvn5bFafXBzGFlAhnCwMUpABPpYGFkWLNm9toJE7cU5z29
 rLYwsGrRdPY/sWedFlUGsV3MVrnbEcjI8FNJRZUtzP1P939F10/3G7xLv30rmrR457RpEZNNL7m
 cZgQA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_read_mft() takes the segment that the attribute list names at vcn 0
for the first segment of an attribute, and the attribute of the base
record when there is no attribute list. ni_find_attr() does the same
when there is no attribute list. None of them checks that the segment
itself starts at vcn 0. A crafted record whose first $DATA segment
starts at a later vcn is therefore used as the start of the attribute:
its runlist is unpacked from that vcn on, and fields that only a first
segment has, such as the compressed size of a compressed attribute
(attr_ondisk_size()), are read from a header that may not have room for
them.

On a valid volume the first segment starts at vcn 0. Reject one that
does not when the inode is read, as ntfs_read_mft() does for other
malformed attributes.

Such a segment can also become the first one later. An attribute list
whose entries all name the base record is removed when the inode
is written, also when one of them is a later segment. Keep the list
then, and check the segment in ni_find_attr() as well.

The next patch accepts a nonzero compression unit in later segments,
which so far kept such a crafted segment off the compressed read and
write paths when there is no attribute list.

Fixes: 82cae269cfa9 ("fs/ntfs3: Add initialization of super block")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs3/frecord.c | 13 +++++++++----
 fs/ntfs3/inode.c   | 10 ++++++++++
 2 files changed, 19 insertions(+), 4 deletions(-)

diff --git a/fs/ntfs3/frecord.c b/fs/ntfs3/frecord.c
index 5e744b994e7..7a5c6a7e91c 100644
--- a/fs/ntfs3/frecord.c
+++ b/fs/ntfs3/frecord.c
@@ -216,8 +216,12 @@ struct ATTRIB *ni_find_attr(struct ntfs_inode *ni, struct ATTRIB *attr,
 			*mi = &ni->mi;
 
 		/* Look for required attribute in primary record. */
-		return mi_find_attr(ni, &ni->mi, attr, type, name, name_len,
+		attr = mi_find_attr(ni, &ni->mi, attr, type, name, name_len,
 				    NULL);
+		/* A later segment needs an attribute list. */
+		if (attr && attr->non_res && attr->nres.svcn)
+			goto out;
+		return attr;
 	}
 
 	/* First look for list entry of required type. */
@@ -654,12 +658,13 @@ static int ni_try_remove_attr_list(struct ntfs_inode *ni)
 
 	le = NULL;
 	while ((le = al_enumerate(ni, le))) {
-		if (!memcmp(&le->ref, &ref, sizeof(ref)))
-			continue;
-
+		/* Without the list, a later segment would look like the first. */
 		if (le->vcn)
 			return 0;
 
+		if (!memcmp(&le->ref, &ref, sizeof(ref)))
+			continue;
+
 		mi = ni_find_mi(ni, ino_get(&le->ref));
 		if (!mi)
 			return 0;
diff --git a/fs/ntfs3/inode.c b/fs/ntfs3/inode.c
index c31423c4e0c..ba96a32b29b 100644
--- a/fs/ntfs3/inode.c
+++ b/fs/ntfs3/inode.c
@@ -147,6 +147,16 @@ static int ntfs_read_mft(struct inode *inode, const struct cpu_str *name,
 		goto attr_unpack_run;
 	}
 
+	/*
+	 * This is the first segment of the attribute: its attribute list
+	 * entry says vcn 0, or there is no attribute list and it is the only
+	 * one. Its header must start at vcn 0 too, or fields that only a
+	 * first segment has, such as the compressed size, are read from a
+	 * later segment that may not have room for them.
+	 */
+	if (attr->non_res && attr->nres.svcn)
+		goto out;
+
 	roff = attr->non_res ? 0 : le16_to_cpu(attr->res.data_off);
 	rsize = attr->non_res ? 0 : le32_to_cpu(attr->res.data_size);
 	asize = le32_to_cpu(attr->size);

-- 
2.56.1

