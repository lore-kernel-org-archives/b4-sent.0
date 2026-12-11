From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 16:37:34 +0000
Subject: [PATCH 6.1.y] xfrm: xfrm_alloc_spi shouldn't use 0 as SPI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-xfrm-spi-61-v1-1-5aa993f62c1c@certik.com>
X-B4-Tracking: v=1; b=H4sIAM0mHGsC/02NwQ6CMBBEf4Xs2UVbTUV+xXhol0VqtCVdNBjCv
 9vqxeO8zLxZQDh5FmirBRK/vPgYclCbCmiw4crou5xB77RRWimc+/RAGT0aheZwbE6GLNG+gbw
 YE/d+/trOYGpVv+Hyw/J0N6apmErRWWF0yQYaChIO3RTjHQvf/j3Aun4A+cjxsqIAAAA=
X-Change-ID: 20261211-xfrm-spi-61-647896cacc38
To: stable@vger.kernel.org
Cc: Sabrina Dubroca <sd@queasysnail.net>, 
 Steffen Klassert <steffen.klassert@secunet.com>, 
 Herbert Xu <herbert@gondor.apana.org.au>, netdev@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797007053; l=2489;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=tYKkNrqOyPLoh4Dy55os9IK3patlQhABzbj1KOthdQ8=;
 b=o5EzGgvSfsVFeBy4z/1JHpelugFmhCkVDfqyYJaCnUjQg/baf6AztGMxrvGyRGjsH6UcxNykh
 gVWKxK8vYXsAG9QNAjygCH/8lwzn4dnC/t0oFG0bBNXdNcD8OvV6Q23
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sabrina Dubroca <sd@queasysnail.net>

commit cd8ae32e4e4652db55bce6b9c79267d8946765a9 upstream.

x->id.spi == 0 means "no SPI assigned", but since commit
94f39804d891 ("xfrm: Duplicate SPI Handling"), we now create states
and add them to the byspi list with this value.

__xfrm_state_delete doesn't remove those states from the byspi list,
since they shouldn't be there, and this shows up as a UAF the next
time we go through the byspi list.

Reported-by: syzbot+a25ee9d20d31e483ba7b@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=a25ee9d20d31e483ba7b
Fixes: 94f39804d891 ("xfrm: Duplicate SPI Handling")
Signed-off-by: Sabrina Dubroca <sd@queasysnail.net>
Reviewed-by: Simon Horman <horms@kernel.org>
Signed-off-by: Steffen Klassert <steffen.klassert@secunet.com>
[ adapted to 6.1.y: retain the existing SPI random selection ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y still picks the candidate with prandom_u32_max(), so only the
context around the new check differs; the added lines are upstream's.

Tested on v6.1.194: x86_64 allmodconfig W=1 build of xfrm_state.o,
base vs patched, no new warnings. Under QEMU/KVM an XFRM_MSG_ALLOCSPI
request with min=max=0 returns SPI 0 on the base kernel and fails with
-ENOENT on the patched one; an IPsec regression suite passes 105/105
on both.
The PF_KEY caller was checked in the source, not exercised.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/xfrm/xfrm_state.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/net/xfrm/xfrm_state.c b/net/xfrm/xfrm_state.c
index 6b4fa60de6d8..86775f0c43d0 100644
--- a/net/xfrm/xfrm_state.c
+++ b/net/xfrm/xfrm_state.c
@@ -2126,6 +2126,8 @@ int xfrm_alloc_spi(struct xfrm_state *x, u32 low, u32 high)
 
 	for (h = 0; h < range; h++) {
 		u32 spi = (low == high) ? low : low + prandom_u32_max(high - low + 1);
+		if (spi == 0)
+			goto next;
 		newspi = htonl(spi);
 
 		spin_lock_bh(&net->xfrm.xfrm_state_lock);
@@ -2141,6 +2143,7 @@ int xfrm_alloc_spi(struct xfrm_state *x, u32 low, u32 high)
 		xfrm_state_put(x0);
 		spin_unlock_bh(&net->xfrm.xfrm_state_lock);
 
+next:
 		if (signal_pending(current)) {
 			err = -ERESTARTSYS;
 			goto unlock;

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-xfrm-spi-61-647896cacc38

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

