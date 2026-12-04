From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Fri, 04 Dec 2026 22:31:27 +0100
Subject: [PATCH 2/2] fs/ntfs3: do not require compression unit 0 in later
 attribute segments
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-b4-ntfs3-extent-checks-v1-2-646a5fb09b0f@proton.me>
References: <20261204-b4-ntfs3-extent-checks-v1-0-646a5fb09b0f@proton.me>
In-Reply-To: <20261204-b4-ntfs3-extent-checks-v1-0-646a5fb09b0f@proton.me>
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2016;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=Voe86nfA9H/V5CPd3BrllEekeKf4+QSkOYulfN/DfQ0=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmxhQ92g+IyP87qvCLoJvFjR3lZa/y3UfZp4YIrRtc6i1
 LSDXh0dpSwMYlwMsmKKLB3/b4T4hHz7tCxOqw9mDisTyBAGLk4BmMiLRQz/Q/7GX7FzKeMXtvyb
 EOKz6k3dAtnu3MvTX7wxv2s5V06Wi5Fh1emSt5sviUbmcn/uXps9Pz/+yN8I9uLm4Mr/VwJ3fiz
 lAgA=
X-Developer-Key: i=ernest.borowski.git@proton.me; a=openpgp;
 fpr=88FFD8544C54F6F2A65E2A8E730769A37A6214FF
X-Endpoint-Received: by B4 Relay for ernest.borowski.git@proton.me/default with auth_id=1589
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

mi_enum_attr() requires the compression unit of every non-resident
attribute segment except the first one of a sparse or compressed
attribute to be 0. ntfs-3g (libntfs ntfs_non_resident_attr_record_add())
writes the standard compression unit (4) into every segment of a
compressed attribute, so a compressed file whose runs no longer fit in
one MFT record cannot be read by ntfs3:

  ntfs3(loop0): ino=7011, mi_enum_attr

and every read returns -EINVAL, while ntfs-3g, the ntfs driver and
ntfsck read and check the file fine. Before commit 2afd4d267e6d
("fs/ntfs3: Mark inode as bad as soon as error detected in
mi_enum_attr()") the segment was silently skipped instead.

ntfs3 never uses the compression unit of a later segment.
attr_is_frame_compressed() and the other users take it from the first
segment. Check it only in the first segment of an attribute that is
neither sparse nor compressed.

Reproduced on a 64 MiB volume with 512-byte clusters and fragmented free
space: ntfs-3g writes a 3 MB compressible file into a compressed
directory; its $DATA takes three MFT records, all with compression unit
4.

Fixes: 4342306f0f0d ("fs/ntfs3: Add file operations and implementation")
Cc: stable@vger.kernel.org
Signed-off-by: Ernest Borowski <ernest.borowski.git@proton.me>
---
 fs/ntfs3/record.c | 7 ++++++-
 1 file changed, 6 insertions(+), 1 deletion(-)

diff --git a/fs/ntfs3/record.c b/fs/ntfs3/record.c
index 7669db5314..16c22e2bb0 100644
--- a/fs/ntfs3/record.c
+++ b/fs/ntfs3/record.c
@@ -381,7 +381,12 @@ struct ATTRIB *mi_enum_attr(struct ntfs_inode *ni, struct mft_inode *mi,
 		if (tot_size > alloc_size)
 			goto out;
 	} else {
-		if (attr->nres.c_unit)
+		/*
+		 * Only the compression unit of the first segment is used.
+		 * ntfs-3g also stores it in the later segments of a compressed
+		 * attribute, so do not insist on 0 there.
+		 */
+		if (!svcn && attr->nres.c_unit)
 			goto out;
 
 		if (alloc_size > mi->sbi->volume.size)

-- 
2.56.1

