From: Rani Hod <rani.hod@gmail.com>
Date: Sat, 05 Dec 2026 17:32:54 +0200
Subject: [PATCH v2] crypto: tcrypt - restore request length in multi-update
 ahash speed tests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261205-tcrypt-ahash-nbytes-v2-1-b988b85e2085@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKUuFGsC/32NywrCMBBFf6XM2pFmNKG68j+ki7xsBuyDJARL6
 b8b+wEuz4F77gbJR/YJ7s0G0RdOPE8V6NSADXoaPLKrDNSSEtRKzDauS0YddAo4mTX7hK4zN7p
 2ROQU1OUS/Ys/R/XZVw6c8hzX46SIn/3fKwIFKm3kRUpLRrePYdT8Ptt5hH7f9y9AJGestgAAA
 A==
X-Change-ID: 20261205-tcrypt-ahash-nbytes-d8b9248222d6
To: "David S. Miller" <davem@davemloft.net>, 
 Herbert Xu <herbert@gondor.apana.org.au>
Cc: linux-crypto@vger.kernel.org
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796484781; l=4554;
 i=rani.hod@gmail.com; s=20261205; h=from:subject:message-id;
 bh=JCVTVD1sL7xMVuw2QW5dbi4wC20TasDwfwBz3tNe2os=;
 b=Zhm3gaY1L+fuhHO91IxxSeKj9HnqX6EnwPR538ndbjzsJBn7vBr2mnRM3x7jQNiPJYOffhFVL
 hJEK3SEVSt2CSCxNFLgXODh5RQPrFTeshfBNBKnNYOTSx5fUSzEyt2s
X-Developer-Key: i=rani.hod@gmail.com; a=ed25519;
 pk=msKXubzoM08p8l4HL893riqpqYVT0Ju8EW8Df0H3xJQ=
X-Endpoint-Received: by B4 Relay for rani.hod@gmail.com/20261205 with auth_id=1754
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 9d7a0ab1c753 ("crypto: ahash - Handle partial blocks in
API"), crypto_ahash_final() is an inline wrapper that sets req->nbytes
to zero and calls crypto_ahash_finup().

test_ahash_speed_common() sets the request length once with
ahash_request_set_crypt(), and test_ahash_jiffies() and
test_ahash_cycles() then run several init/update/final rounds on that
request. The final() at the end of the first round clears req->nbytes,
so every update() in later rounds hashes zero bytes. The results are
still reported as if blen bytes had been hashed in each round, which
inflates the multi-update figures (plen < blen) by up to two orders of
magnitude. The single-update cases (plen == blen) go through
crypto_ahash_digest() and are not affected.

For example, sha256-lib under QEMU (x86_64, TCG), "tcrypt.mode=404
tcrypt.sec=1", in bytes/sec:

  test  block  per update      before       after
    15   4096        1024  1652248576    46739456
    16   4096        4096    49266688    52375552
    20   8192        4096  3241795584    52166656
    21   8192        8192    45522944    54394880

Tests 16 and 21 are single-update cases and serve as a baseline.

The cycles mode (tcrypt.sec=0) shows the same: test 15 went from
1 cycle/byte to 92 cycles/byte, against 106 cycles/byte for test 16.

Restore the request length at the start of every round. In
test_ahash_cycles() this is done before get_cycles(), so it is not
counted in the measurement.

The problem was found while testing an out-of-tree hash driver. A
counter in the driver showed that a whole tcrypt run issued only as
many update requests to the hardware as the first round needs. The
analysis, the fix and this changelog were prepared with the help of an
AI coding assistant (Claude Opus 5.5) and reviewed by the submitter.

Fixes: 9d7a0ab1c753 ("crypto: ahash - Handle partial blocks in API")
Signed-off-by: Rani Hod <rani.hod@gmail.com>
---
Testing: x86_64 defconfig with CONFIG_CRYPTO_BENCHMARK=y, booted under
QEMU (TCG), "tcrypt.mode=404" with sec=1 and sec=0, with and without
this patch (the numbers above). crypto/tcrypt.o builds without warnings
with W=1.

A backport to v6.18.64 was also run on a Banana Pi BPI-RV2 (Siflower
SF21H8898, riscv64) with an out-of-tree driver for the SoC's hash
engine, "mode=400 alg=siflower-ce-sha1 sec=1". For each block size, the
multi-update tests now report lower throughput than the single-update
test, as expected, since they hash the same data in more calls; before
this patch they reported higher throughput. The driver's count of update
requests sent to the hardware (418263) matches exactly the number
expected from the reported opers/sec of each test.

Not tested with any in-tree hardware ahash driver.

The bug only affects benchmark output, so I have not added a Cc to
stable; v6.16 and later are affected if you want it backported.
---
Changes in v2:
- Drop the Co-authored-by: tag; the AI assistance is disclosed in the
  changelog.
- Link to v1: https://lore.kernel.org/r/20261205-tcrypt-ahash-nbytes-v1-1-6ab5355c2ba0@gmail.com
---
 crypto/tcrypt.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/crypto/tcrypt.c b/crypto/tcrypt.c
index e6834bdde9b99232134c82e04e0270ccf8e1df10..2a137d63476f3bededd62eee048f63cd7bd746f1 100644
--- a/crypto/tcrypt.c
+++ b/crypto/tcrypt.c
@@ -763,6 +763,8 @@ static int test_ahash_jiffies(struct tcrypt_ahash_request *treq, int blen,
 
 	for (start = jiffies, end = start + secs * HZ, bcount = 0;
 	     time_before(jiffies, end); bcount++) {
+		/* crypto_ahash_final() clears req->nbytes, so restore it */
+		ahash_request_set_crypt(req, req->src, out, plen);
 		ret = do_one_ahash_op(treq, crypto_ahash_init(req));
 		if (ret)
 			return ret;
@@ -834,6 +836,7 @@ static int test_ahash_cycles(struct tcrypt_ahash_request *treq, int blen,
 
 	/* Warm-up run. */
 	for (i = 0; i < 4; i++) {
+		ahash_request_set_crypt(req, req->src, out, plen);
 		ret = do_one_ahash_op(treq, crypto_ahash_init(req));
 		if (ret)
 			goto out;
@@ -851,6 +854,8 @@ static int test_ahash_cycles(struct tcrypt_ahash_request *treq, int blen,
 	for (i = 0; i < 8; i++) {
 		cycles_t start, end;
 
+		ahash_request_set_crypt(req, req->src, out, plen);
+
 		start = get_cycles();
 
 		ret = do_one_ahash_op(treq, crypto_ahash_init(req));

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261205-tcrypt-ahash-nbytes-d8b9248222d6

Best regards,
-- 
Rani Hod <rani.hod@gmail.com>

