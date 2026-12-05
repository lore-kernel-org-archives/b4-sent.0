From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sat, 05 Dec 2026 19:27:14 +0100
Subject: [PATCH v2 2/3] fs/ntfs3: reject a first attribute segment that
 does not start at vcn 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-b4-ntfs3-extent-checks-v2-2-dc320696db6a@proton.me>
References: <20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me>
In-Reply-To: <20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me>
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2087;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=ampVuI2v9vJHbDoMZ4Pg40HDyMbUFT49qyGmW5io25g=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyR8MaJEtXejj+iwo8uqlD9zTs7TTV4au/z+sy9/3Xjb
 b4z6+p0lLIwiHExyIopsnT8vxHiE/Lt07I4rT6YOaxMIEMYuDgFYCIzkhgZtqWv+nvih9TEQJ5z
 Qo9ml/ab+Atcv1peq6DcWarG//cLNyND0w3hKKlV+rM/rr6+fr78l57qC4eLREX83b3sAk+HPBf
 gAwA=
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

The next patch accepts a nonzero compression unit in later segments,
which so far kept such a crafted segment off the compressed read and
write paths when there is no attribute list.

Fixes: 82cae269cfa9 ("fs/ntfs3: Add initialization of super block")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs3/inode.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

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

