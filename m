From: Lewis Lakerink <lewis@retsim.com>
Subject: [PATCH 0/2] mailbox: mtk-gpueb: fix rx_status race and noirq
 suspend IRQ
Date: Wed, 30 Dec 2026 10:14:36 +1100
Message-Id: <20261230-upstream-mtk-gpueb-mbox-v1-0-e451d8ded5b2@retsim.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvQRrTqVcRFE//UUdKGTCKF0
 rsbdfkt3ltJkQRKl2alhLeozFNFt2vIPYZpBMu9mkxrjp3Zt1yi5oQhcMgvHmOB5WDnheHP/eH
 kXW/hqNYxwcvyO19vf2uxT7j83dG2fQAbOyG/ewAAAA==
X-Change-ID: 20261230-upstream-mtk-gpueb-mbox-ef9758fc7bec
To: Jassi Brar <jassisinghbrar@gmail.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: Nicolas Frattaroli <nicolas.frattaroli@collabora.com>, 
 Venkat Yadlapati <venkat.yadlapati@gmail.com>, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Lewis Lakerink <lewis@retsim.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798586112; l=2325;
 i=lewis@retsim.com; s=default; h=from:subject:message-id;
 bh=TAJV5NPBIIo3LCLc6vILf3JpoK8chE2GUzgXXpoIxRM=;
 b=MG5RmI8OnWuo4dzRlVzlzBy2iO+fp4eWK+rZ4Xc2iv3xeYXk6fi1sWf8X8lbuFPs7lcnmodVN
 emfB8Xow81IDc4OC3EZ9LNYiEsRnbcrzangU2UFtWs6gosSiYjMQV6w
X-Developer-Key: i=lewis@retsim.com; a=ed25519;
 pk=CexlkDNYh7/WrDMRbcGAlwteGmxj/CqQNuMsW1iGNOs=
X-Endpoint-Received: by B4 Relay for lewis@retsim.com/default with auth_id=2048
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi all,

This series fixes two bugs in mtk-gpueb-mailbox that I ran into while
getting s2idle working on a Lenovo Chromebook Plus 14
(google,navi-sku5, MT8196):

1. mtk_gpueb_mbox_thread() clears ch->rx_status after calling
   mbox_chan_received_data(), which races against back-to-back IPIs
   from woken callers and can leave a stack-allocated message pointer
   stranded in chan->msg_data[].
2. mtk_gpueb_mbox_startup() doesn't pass IRQF_NO_SUSPEND, so
   mtk-mfg-pmdomain power_off() / power_on() IPIs time out inside
   genpd_{suspend,resume}_noirq() once suspend_device_irqs() masks the
   mailbox IRQ.

Regarding the pending MT6983 GPU series, Venkat Yadlapati's December
2026 submission ("mailbox: mtk-gpueb: Add MT6983") adds a per-variant
irq_no_suspend flag for MT6983 only. Since MT8196 hits the same
genpd_suspend_noirq() timeout, patch 2 passes IRQF_NO_SUSPEND
unconditionally so MT8196 and stable kernels get the fix too, and the
MT6983 series can drop the variant flag if this lands first.

I compile-tested both patches individually on vanilla v7.4 with
ARCH=arm64 LLVM=1 W=1 and got zero warnings, and boot-tested this exact
series on the MT8196 Chromebook running v7.4 with the cabochon/linux
rauru-7.3 patch stack and local mtk-mfg-pmdomain GHPM/clock fixes
(details in each patch). I haven't tested full s2idle on vanilla v7.4
without those mtk-mfg-pmdomain fixes.

Following Documentation/process/generated-content.rst, I used an AI
coding assistant to help audit the mailbox/genpd concurrency paths,
suggest the atomic_cmpxchg() refinement, draft the commit messages and
cover letter, and run the clean v7.4 build and checkpatch checks. I did
all the hardware debugging and testing on my MT8196 Chromebook, and I've
reviewed every line of the patches myself.

Thanks,
Lewis

Signed-off-by: Lewis Lakerink <lewis@retsim.com>
---
Lewis Lakerink (2):
      mailbox: mtk-gpueb: clear rx_status before mbox_chan_received_data()
      mailbox: mtk-gpueb: request IRQ with IRQF_NO_SUSPEND

 drivers/mailbox/mtk-gpueb-mailbox.c | 5 +++--
 1 file changed, 3 insertions(+), 2 deletions(-)
---
base-commit: 87b69755cfd30f028f8f8822a7f1ea88036f7d88
change-id: 20261230-upstream-mtk-gpueb-mbox-ef9758fc7bec

Best regards,
--  
Lewis Lakerink <lewis@retsim.com>

