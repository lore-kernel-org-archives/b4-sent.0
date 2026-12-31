From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Thu, 31 Dec 2026 18:11:48 +0100
Subject: [PATCH v9 16/16] ntfs: keep attributes resident that must be,
 whatever $AttrDef says
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261231-b4-ntfs-compress-fix-v9-16-42fb848c3f49@proton.me>
References: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
In-Reply-To: <20261231-b4-ntfs-compress-fix-v9-0-42fb848c3f49@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1425;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=7clA2ynRtI3Ml8gj0HVdBSI/rF3Q23ghb9+zKg0ZtsM=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyznuN39KI+FO7fWFW3SUZxTtGS39n9fnlvhdZ9r4i6e
 fV43tEpHaUsDGJcDLJiiiwd/2+E+IR8+7QsTqsPZg4rE8gQBi5OAZjIhRaGX8w2kQJ/nd9q9bUd
 n2g6tbBdgON0eP8xqbuWf2xNmZvztzMynGyrXFl2TKk4a22MbJrO37x3173mTOC8uHGG6waX9af
 XcQIA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_attr_can_be_non_resident() looks the attribute type up in $AttrDef
of the volume. On a crafted volume, that file can allow a non-resident
$INDEX_ROOT. When the index root grows, __ntfs_attr_make_non_resident()
then converts it and stores the compressed sizes over the index geometry
of the directory inode, and the directory code reads the header
of the non-resident attribute as a resident one. Other types, such
as $FILE_NAME, are refused by the driver itself when it reads them
the next time.

Always refuse the types that ntfs_attr_type_is_resident_only() lists.
Since compressed directories can grow their index root, they get here
as well.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index c9cdc2951e3..34e3eec90bb 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -1844,6 +1844,9 @@ static int ntfs_attr_can_be_non_resident(const struct ntfs_volume *vol,
 {
 	struct attr_def *ad;
 
+	/* Whatever $AttrDef says: the driver does not read them otherwise. */
+	if (ntfs_attr_type_is_resident_only(type))
+		return -EPERM;
 	/* Find the attribute definition record in $AttrDef. */
 	ad = ntfs_attr_find_in_attrdef(vol, type);
 	if (unlikely(!ad))

-- 
2.98.0

