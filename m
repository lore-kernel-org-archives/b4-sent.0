From: Ernest Borowski <ernest.borowski.git@proton.me>
Date: Sat, 05 Dec 2026 19:27:15 +0100
Subject: [PATCH v2 3/3] fs/ntfs3: do not require compression unit 0 in
 later attribute segments
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-b4-ntfs3-extent-checks-v2-3-dc320696db6a@proton.me>
References: <20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me>
In-Reply-To: <20261205-b4-ntfs3-extent-checks-v2-0-dc320696db6a@proton.me>
To: Konstantin Komarov <almaz.alexandrovich@paragon-software.com>
Cc: Zhan Xusheng <zhanxusheng1024@gmail.com>, 
 Joas Antonio dos Santos <joasantonio108@gmail.com>, ntfs3@lists.linux.dev, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Ernest Borowski <ernest.borowski.git@proton.me>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2143;
 i=ernest.borowski.git@proton.me; s=default; h=from:subject:message-id;
 bh=xNRKFHy9pfUErH3/4kbcMCf7k3oAwwGKN2MkgLLl1dE=;
 b=owGbwMvMwCVWzJ65uCpJ5D/jabUkhmyR8Eah3+fjLLwcjRMOn0gSamcX1I1I1Ck5Z3V71W7zg
 Kl9vqs6SlkYxLgYZMUUWTr+3wjxCfn2aVmcVh/MHFYmkCEMXJwCMBHTqYwMvxP3hW8RiDE/9UMv
 ZPadyuScpv4Ha37MybloKzPfYH/veYb/lTt+TEtpMfN0NG/eIDh/s9f0l49cny3Ic+36pholvmM
 fKwA=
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
ntfsck read and check the file fine. The segment was silently skipped
instead before
commit 2afd4d267e6d ("fs/ntfs3: Mark inode as bad as soon as error detected in mi_enum_attr()").

ntfs3 never uses the compression unit of a later segment.
attr_is_frame_compressed() and the other users take it from the first
segment, and since the previous patch a later segment is never taken
for the first one, also in a record without an attribute list. Check it
only in the first segment of an attribute that is neither sparse nor
compressed.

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
index 050af1b0019..b24a7cccc78 100644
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

