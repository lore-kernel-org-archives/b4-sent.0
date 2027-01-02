From: Fedor Truntsev <ftruncev@gmail.com>
Date: Sat, 02 Jan 2027 05:57:37 -0600
Subject: [PATCH] io_uring: remove stale cacheline alignment from struct
 io_hash_bucket
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-io-uring-hash-bucket-unalign-v1-1-9b25f9a53f54@gmail.com>
X-B4-Tracking: v=1; b=H4sIADDmOGsC/x3MwQqEIBCA4VeJOe+ACpXsq0QHs0mHlil0jSB69
 6TLD9/lvyBTYsrwbS5IdHDmTSr0pwEfnQRCnqvBKNMrrQzyhiWxBIwuR5yKX+mPRdyPg6C1vrd
 drW4J6mJPtPD57ofxvh9gBg3YbgAAAA==
To: axboe@kernel.dk
Cc: io-uring@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Fedor Truntsev <ftruncev@gmail.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798891056; l=1909;
 i=ftruncev@gmail.com; s=20270101; h=from:subject:message-id;
 bh=DL6McUPwhdYLNGWysd+A4bLWKa1vZpHz7bJs57s0szg=;
 b=xt8ZVfst5bcukk7y/8YIyeEBJDHZPVNEca0t13k/QqsaZdbc/KeXctTIbRNrCYL7ICkVcDqJ3
 bdNOxbNajAYCckxWa9FTcXJhM0VCVew09pgDFZXNMQZHgl0HDzd3jY9
X-Developer-Key: i=ftruncev@gmail.com; a=ed25519;
 pk=gOiF6ZDBg7UvEnd2gP8u7/MWbBAQrRWPdd7GOrA51t4=
X-Endpoint-Received: by B4 Relay for ftruncev@gmail.com/20270101 with auth_id=2089
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

struct io_hash_bucket contains only a single struct hlist_head pointer
(8 bytes on 64-bit) and is used exclusively for ctx->cancel_table,
whose accesses are serialized under ctx->uring_lock rather than
per-bucket locks.

The leftover ____cacheline_aligned_in_smp annotation pads each 8-byte
bucket to a full cacheline (64 bytes on x86_64, 128 bytes on 128-byte
cacheline architectures), inflating a 256-bucket cancel_table from
2 KiB to 16 KiB (or 32 KiB) and multiplying cacheline touches by 8x-16x
during full-table scans (io_poll_file_find(), io_poll_cancel_all(),
io_poll_remove_all(), and fdinfo).

Drop ____cacheline_aligned_in_smp from struct io_hash_bucket so 8
buckets pack per 64-byte cacheline (verified with pahole: size 64 -> 8
bytes on x86_64).

Tested on Linux 7.4.0 x86_64 KVM (AMD Ryzen 9 7950X, 16 vCPU,
CONFIG_PROVE_LOCKING=y, 0 warnings) with cq_entries=8192 (256 buckets,
16 KiB -> 2 KiB) running 99,968 IORING_ASYNC_CANCEL_FD lookups across 3
interleaved pairs:

  Before (median): 222.48 ms (2225.5 ns/op)
  After  (median): 200.05 ms (2001.1 ns/op, -10.1%)

Compiled with W=1 (0 warnings) for both CONFIG_IO_URING=y and
CONFIG_IO_URING=n.

Signed-off-by: Fedor Truntsev <ftruncev@gmail.com>
---
 include/linux/io_uring_types.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/include/linux/io_uring_types.h b/include/linux/io_uring_types.h
index 8111b8ea9..5c155c9df 100644
--- a/include/linux/io_uring_types.h
+++ b/include/linux/io_uring_types.h
@@ -102,7 +102,7 @@ struct io_file_table {
 
 struct io_hash_bucket {
 	struct hlist_head	list;
-} ____cacheline_aligned_in_smp;
+};
 
 struct io_hash_table {
 	struct io_hash_bucket	*hbs;

---
base-commit: 4282ca8931bb8199f569bb2bb46752b22b6b31f4
change-id: 20270102-io-uring-hash-bucket-unalign-88c78688c15e

Best regards,
-- 
Fedor Truntsev <ftruncev@gmail.com>

