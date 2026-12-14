From: Weidong Wang <weidongw@illinois.edu>
Date: Mon, 14 Dec 2026 17:35:25 -0600
Subject: [PATCH] udf: Use the parent's generation in connectable file
 handles
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-kbug-l3197-v1-1-abe41dea0759@illinois.edu>
X-B4-Tracking: v=1; b=H4sIADx9IGsC/yXMSw5AMBRA0a3IG2vSj/htRQy0Hh6CtCoSsXfF8
 AzuvcChJXRQRhdYPMjRugSIOAIzNEuPjNpgkFymQoqETdr3bFaiyJjkRc6NVoqnGkKwWezo/GZ
 V/dt5PaLZ3wPc9wNqhNFgbgAAAA==
X-Change-ID: 20261214-kbug-l3197-20980cb3306b
To: Jan Kara <jack@suse.cz>
Cc: Al Viro <viro@zeniv.linux.org.uk>, linux-kernel@vger.kernel.org, 
 Weidong Wang <weidongw@illinois.edu>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797291324; l=1565;
 i=weidongw@illinois.edu; s=20261108; h=from:subject:message-id;
 bh=goWWqXZ1o2KXgRGRf9iaCCfR7G/A6lCRtSfFItgQc8k=;
 b=WNDIhhg60bCzuvwCmX2XruXHrsFRqKc7SZwspuq4ezgu6W9r3BE5FqvMwGlQu4kR92H5JEMLA
 VMVJ3IA10imB+X6GhjyE+cgZqC02lxKpMFk5vXFNX5LT4kgqFt/xy2p
X-Developer-Key: i=weidongw@illinois.edu; a=ed25519;
 pk=DR2S1xPEa5sELrWPfOpvUphJQ2VHC+MDc/wJavE/ifg=
X-Endpoint-Received: by B4 Relay for weidongw@illinois.edu/20261108 with auth_id=1449
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

udf_encode_fh() stores the child inode's i_generation in
parent_generation. udf_fh_to_parent() checks that field against the
parent inode's i_generation, which is the per-inode i_unique, so the
check fails with -ESTALE whenever the two differ and the parent of a
connectable handle cannot be resolved. Store the parent's generation.

Found by a static analysis tool.

Fixes: b0b0382bb490 ("->encode_fh() API change")
Signed-off-by: Weidong Wang <weidongw@illinois.edu>
---
The fix and the changelog were drafted with AI assistance (Claude Code,
with a second review by OpenAI Codex), then reviewed by the submitter.

Testing:
- Compile-tested on x86_64 (allmodconfig, W=1): fs/udf/namei.o; no new
  warnings.
- checkpatch.pl --strict: no errors or warnings.
---
 fs/udf/namei.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/udf/namei.c b/fs/udf/namei.c
index 42d000fe9d6b..c6c0f1c55daf 100644
--- a/fs/udf/namei.c
+++ b/fs/udf/namei.c
@@ -999,7 +999,7 @@ static int udf_encode_fh(struct inode *inode, __u32 *fh, int *lenp,
 		location = UDF_I(parent)->i_location;
 		fid->udf.parent_block = location.logicalBlockNum;
 		fid->udf.parent_partref = location.partitionReferenceNum;
-		fid->udf.parent_generation = inode->i_generation;
+		fid->udf.parent_generation = parent->i_generation;
 		*lenp = 5;
 		type = FILEID_UDF_WITH_PARENT;
 	}

---
base-commit: 741be8d29b7ed4f9410ff8e70589e93b816f150a
change-id: 20261214-kbug-l3197-20980cb3306b

Best regards,
--  
Weidong Wang <weidongw@illinois.edu>

