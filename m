From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Tue, 22 Dec 2026 17:37:42 +0100
Subject: [PATCH v8 16/16] ntfs: keep $INDEX_ROOT resident whatever $AttrDef
 says
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ntfs-compress-fix-v8-16-5d8186590318@proton.me>
References: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
In-Reply-To: <20261222-b4-ntfs-compress-fix-v8-0-5d8186590318@proton.me>
To: Namjae Jeon <linkinjeon@kernel.org>, Hyunchul Lee <hyc.lee@gmail.com>, 
 Baolin Liu <liubaolin12138@163.com>
Cc: ntfs@lists.linux.dev, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=1256;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=YMI8Ym9M1hM+Y4yfVOd892+DCuqF4ZLTCWsLBgU+Rhs=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyt5Z53cmfY+yzqSxGeuu3fra1N++7dfWetu/TY0YuZI
 f8WqjpO7ChlYRDjYpAVU2Tp+H8jxCfk26dlcVp9MHNYmUCGMHBxCsBEtu5mZFjlmKd+2jfGQXyD
 glG7lGLolNQyf9GezoI/F3e41C1h/crw34Nf391vscsN2QvnqrgPyfYf17zkF/9oqcraXu6p199
 qsQMA
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ntfs_attr_can_be_non_resident() looks the attribute type up in $AttrDef
of the volume. On a crafted volume, that file can allow a non-resident
$INDEX_ROOT. When the index root grows, __ntfs_attr_make_non_resident()
then converts it and stores the compressed sizes over the index geometry
of the directory inode, and the directory code reads the header
of the non-resident attribute as a resident one.

Always refuse it. Since compressed directories can grow their index
root, they get here as well.

Fixes: 495e90fa3348 ("ntfs: update attrib operations")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs/attrib.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/fs/ntfs/attrib.c b/fs/ntfs/attrib.c
index d29bef47862..9eb1bbe9d37 100644
--- a/fs/ntfs/attrib.c
+++ b/fs/ntfs/attrib.c
@@ -1844,6 +1844,9 @@ static int ntfs_attr_can_be_non_resident(const struct ntfs_volume *vol,
 {
 	struct attr_def *ad;
 
+	/* Whatever $AttrDef says: directory code reads it in the MFT record. */
+	if (type == AT_INDEX_ROOT)
+		return -EPERM;
 	/* Find the attribute definition record in $AttrDef. */
 	ad = ntfs_attr_find_in_attrdef(vol, type);
 	if (unlikely(!ad))

-- 
2.56.1

