From: Jai Menon <jai.menon@datadoghq.com>
Date: Mon, 30 Nov 2026 15:32:57 +0000
Subject: [PATCH] arm64: csum: Fix carry loss in ip_fast_csum()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261130-arm64-ip-fast-csum-carry-v1-1-009f6a39adad@datadoghq.com>
X-B4-Tracking: v=1; b=H4sIACiXDWsC/yWMQQrCMBBFr1Jm7UASNKhXEReTOLEREstMK0rp3
 U10+T7/vRWUJbPCeVhB+JU1P2sDuxsgjlTvjPnWGJxx3lp3RJLi95gnTKQzRl0KRhL5IB8MsfM
 nMilC0yfhlN+/9OX6Z13Cg+Pce/0RSBmDUI1jn0oLssC2fQG6wXCalQAAAA==
X-Change-ID: 20261128-arm64-ip-fast-csum-carry-e50ae269a0fc
To: Catalin Marinas <catalin.marinas@arm.com>, 
 Will Deacon <will@kernel.org>
Cc: Mark Rutland <mark.rutland@arm.com>, 
 linux-arm-kernel@lists.infradead.org, Jai Menon <jai.menon@datadoghq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796052787; l=2716;
 i=jai.menon@datadoghq.com; s=20261128; h=from:subject:message-id;
 bh=KCS5B+Qo6V7MFJTQF61LA6sh8sKP8NhzA9zM7leCW8g=;
 b=oo7K7SvZNo2qcrHVN1pFtD6+HgNNs7qSG4w5qDMxzxhar/mMYty9hFqjprsbcst2JUwU/5XtB
 vTNziDMlbgqCXB6gU3QQ2G+KDU+tne/82nbwTzVYcYFf5anZMU1QBKf
X-Developer-Key: i=jai.menon@datadoghq.com; a=ed25519;
 pk=EuoMlBYnUl5qlgxjoTOoEFnnjJ2ZS6chLTxI22v+Nwc=
X-Endpoint-Received: by B4 Relay for jai.menon@datadoghq.com/20261128 with auth_id=1678
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ip_fast_csum() accumulates the trailing 32-bit header words without
end-around carry. Overflow of the 64-bit accumulator produces
incorrect IPv4 header checksums on TX and false checksum failures on RX.

Preserve the end-around carry while retaining two loads for a typical
20-byte IPv4 header.

An AI-based formal verification tool identified the carry loss in the
arm64 IPv4 receive path.

Fixes: 0e455d8e80aa ("arm64: Implement optimised IP checksum helpers")
Cc: stable@vger.kernel.org
Signed-off-by: Jai Menon <jai.menon@datadoghq.com>
---
All five arm64 checksum KUnit tests passed with GCC 15.2 and Clang 22.
Reference checks covered all valid IPv4 header lengths, all byte
alignments modulo 16, and both byte orders.

For a compile-time header length of 20 bytes, both compilers emit 12
instructions before and after the change. The microbenchmark used
cache-hot 20-byte inputs and 17 batches of 1,048,576 calls on a pinned
Neoverse-N1 core. Both rows use 20-byte headers. Each cell shows the
median before and after the change.

Length argument         GCC 15.2 (cycles/call)   Clang 22 (cycles/call)
Compile-time constant   6.21 -> 6.26             6.39 -> 6.58
Runtime value           7.54 -> 6.36             9.08 -> 6.78

An AI agent assisted with drafting and testing this patch.
---
 arch/arm64/include/asm/checksum.h | 21 ++++++++++++++-------
 1 file changed, 14 insertions(+), 7 deletions(-)

diff --git a/arch/arm64/include/asm/checksum.h b/arch/arm64/include/asm/checksum.h
index dc52b7336..d32969b16 100644
--- a/arch/arm64/include/asm/checksum.h
+++ b/arch/arm64/include/asm/checksum.h
@@ -23,18 +23,25 @@ static inline __sum16 csum_fold(__wsum csum)
 static inline __sum16 ip_fast_csum(const void *iph, unsigned int ihl)
 {
 	__uint128_t tmp;
-	u64 sum;
+	u64 sum, tail;
 	int n = ihl; /* we want it signed */
 
 	tmp = *(const __uint128_t *)iph;
-	iph += 16;
+	tail = *(const u32 *)(iph + 16);
+	iph += 20;
 	n -= 4;
-	tmp += ((tmp >> 64) | (tmp << 64));
-	sum = tmp >> 64;
-	do {
-		sum += *(const u32 *)iph;
+	while (--n > 0) {
+		tail += *(const u32 *)iph;
 		iph += 4;
-	} while (--n > 0);
+	}
+
+	/* Feed the pair's carry into the tail addition, then fold its carry. */
+	asm("adds\t%0, %1, %2\n\t"
+	    "adcs\t%0, %0, %3\n\t"
+	    "adc\t%0, %0, xzr"
+	    : "=&r" (sum)
+	    : "r" ((u64)tmp), "r" ((u64)(tmp >> 64)), "r" (tail)
+	    : "cc");
 
 	sum += ((sum >> 32) | (sum << 32));
 	return csum_fold((__force __wsum)(sum >> 32));

---
base-commit: 7cd8495c0f16275c4f9abe1cef09a7b5fcd6d046
change-id: 20261128-arm64-ip-fast-csum-carry-e50ae269a0fc

Best regards,
--  
Jai Menon <jai.menon@datadoghq.com>

