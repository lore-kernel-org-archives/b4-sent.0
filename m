From: Ruidong Han <rdhan@smu.edu.sg>
Date: Sun, 06 Dec 2026 23:18:13 +0800
Subject: [PATCH 6.1.y] wifi: brcmfmac: shut down the coexistence timer on
 detach
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-brcmfmac-6-1-v1-1-f56ad0e483f0@smu.edu.sg>
X-B4-Tracking: v=1; b=H4sIALR8FWsC/yWMQQ6CMBQFr0Le2t/QVhr0KsYFLR/9JqBplUBI7
 07V5UwysyFxFE44Vxsiz5LkORXQhwrh3k03JukLw9TGaVM78jGMw9gFcqSpsb49Nf3RtNaiJK/
 Igyy/3QVOabXi+tfp4x8c3t8Vct4BGqGruHcAAAA=
X-Change-ID: 20261206-brcmfmac-6-1-53b895d42833
To: stable@vger.kernel.org
Cc: linux-wireless@vger.kernel.org, brcm80211-dev-list.pdl@broadcom.com, 
 SHA-cyfmac-dev-list@infineon.com, aspriel@gmail.com, 
 franky.lin@broadcom.com, hante.meuleman@broadcom.com, duoming@zju.edu.cn, 
 rob_garcia@163.com, Ruidong Han <rdhan@smu.edu.sg>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796570292; l=2124;
 i=rdhan@smu.edu.sg; s=20261206; h=from:subject:message-id;
 bh=5vL9vkI2z8k5VkndCm0Orb+dv7fGcxVyWHXdSMwVp4I=;
 b=G14MY+YZhVsaWIDwXnBng2kmjXixTtNi2Cl7kh5wQmCmFbgQseY4nrJ+P/26ai1xoPwv/h5oq
 glYUFRV0H++C/oCoQ1+i1K2l1+VfFQnV+xkwtP6l4VeEbwSXuMvQYjT
X-Developer-Key: i=rdhan@smu.edu.sg; a=ed25519;
 pk=fIIMTvwLojwKL077x9p9rc5yWTqMT45WhfJMPkjDiSk=
X-Endpoint-Received: by B4 Relay for rdhan@smu.edu.sg/20261206 with auth_id=1766
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

[ Upstream commit 9cb83d4be0b9b697eae93d321e0da999f9cdfcfc ]

This patch targets linux-6.1.y. The detach path in v6.6.164 and
v6.12.121 already uses timer_shutdown_sync().

The 6.1.y backport made timer deletion unconditional in
brcmf_btcoex_detach(), but kept del_timer_sync(). This waits for the
timer callback to finish but does not prevent a concurrently running
brcmf_btcoex_handler() worker from rearming the timer with mod_timer()
before cancel_work_sync() returns, leaving the timer pending after
kfree(cfg->btcoex) and causing a use-after-free. Clearing timer_on
does not prevent the worker from calling mod_timer().

Use timer_shutdown_sync() before cancel_work_sync(), matching the
upstream teardown. The timer shutdown API has been available in 6.1.y
since commit 59b82a2e0c168 ("timers: Provide timer_shutdown[_sync]()").

The difference was identified by comparing the upstream and 6.1.y
implementations.

Build-tested before and after the change on v6.1.194 with W=1:
x86-64 (GCC 13, built-in brcmfmac), arm64 (Clang 18, brcmfmac.o), and
i386 (GCC 13, btcoex.o and timer.o).

Fixes: ae58f70bde04 ("wifi: brcmfmac: fix use-after-free when rescheduling brcmf_btcoex_info work")
Signed-off-by: Ruidong Han <rdhan@smu.edu.sg>
---
 drivers/net/wireless/broadcom/brcm80211/brcmfmac/btcoex.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/btcoex.c b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/btcoex.c
index f46e40900..8a3141693 100644
--- a/drivers/net/wireless/broadcom/brcm80211/brcmfmac/btcoex.c
+++ b/drivers/net/wireless/broadcom/brcm80211/brcmfmac/btcoex.c
@@ -392,7 +392,7 @@ void brcmf_btcoex_detach(struct brcmf_cfg80211_info *cfg)
 	if (!cfg->btcoex)
 		return;
 
-	del_timer_sync(&cfg->btcoex->timer);
+	timer_shutdown_sync(&cfg->btcoex->timer);
 	cfg->btcoex->timer_on = false;
 
 	cancel_work_sync(&cfg->btcoex->work);

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261206-brcmfmac-6-1-53b895d42833

Best regards,
--  
Ruidong Han <rdhan@smu.edu.sg>

