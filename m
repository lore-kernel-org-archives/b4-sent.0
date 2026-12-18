From: Roland Dreier <rolanddreier@rivian.com>
Subject: [PATCH v2 0/3] dmaengine: dw-axi-dmac: Fix LLP search, error
 reporting, and error dump
Date: Fri, 18 Dec 2026 02:59:17 +0000
Message-Id: <20261218-dw-axi-fixes-v2-0-aab5b5ae0998@rivian.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAIWhJGsC/3WNwQ6CMBBEf4Xs2TVtwZJ68j8Mh0IXWRPBtFgxh
 H+3xbPHl5k3s0IgzxTgXKzgKXLgaUygDgV0gx1vhOwSgxJKSyE0ujfahbHnhQJWvdDa1s7USkB
 Snp72IBnX5sfh1d6pm/NGbgwc5sl/9r8oc+/PdJQosGxLaag6aWfKi+fIdjx20wOabdu+DAXit
 rsAAAA=
X-Change-ID: 20261006-dw-axi-fixes-4f066a7d9720
To: Eugeniy Paltsev <Eugeniy.Paltsev@synopsys.com>, 
 Vinod Koul <vkoul@kernel.org>, Frank Li <Frank.Li@kernel.org>
Cc: dmaengine@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Roland Dreier <rolanddreier@rivian.com>, Frank Li <Frank.Li@nxp.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797562772; l=1311;
 i=rolanddreier@rivian.com; s=20260814; h=from:subject:message-id;
 bh=UOg95IlcR2KthjSRIFEwFUPnO5qfi8kj900ZoMvA8aE=;
 b=/uDrqSEnOnujGXmPgwWuZFPaPjW2Dp09LIMxq2uSl/E/p+TdnR4Hqw/EelTpGS41Y055tf/23
 uiJPMRBY51CBWhmF6n3Wecic+98V8K6VvBUCC43t39hnGnwchXkGV1v
X-Developer-Key: i=rolanddreier@rivian.com; a=ed25519;
 pk=C7SBXsDIlarq7BpINqyDL67XV/AGNqNt09NCCpFcExk=
X-Endpoint-Received: by B4 Relay for rolanddreier@rivian.com/20260814 with auth_id=952
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Jia Wang fixed an out-of-bounds read in the LLI dump in commit
e6b49f8016ee ("dmaengine: dw-axi-dmac: Fix LLI dump out-of-bounds access").
The first patch is the same fix for the cyclic LLP search.

The other two patches report failed transfers to clients through
tx_result and add the error type and channel registers to log
messages. They do the LLI dump for descriptor and programming
errors.

Signed-off-by: Roland Dreier <rolanddreier@rivian.com>
---
Changes in v2:
- Rebase on dmaengine/next as requested by Vinod. Use vchan_chan_dev()
  in the error log to match the current driver.
- Carry Frank Li's Reviewed-by on all three patches.
- Link to v1: https://patch.msgid.link/20261006-dw-axi-fixes-v1-0-3b319e456d93@rivian.com

---
Roland Dreier (3):
      dmaengine: dw-axi-dmac: Bound the cyclic LLP search to the descriptor
      dmaengine: dw-axi-dmac: Report failed transfers in the descriptor result
      dmaengine: dw-axi-dmac: Decode errors in the transfer failure log

 drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c | 56 +++++++++++++++++++++++---
 1 file changed, 50 insertions(+), 6 deletions(-)
---
base-commit: f09bbc0b0bf9dd8cb3145f2d6d4f7a26130f32e0
change-id: 20261006-dw-axi-fixes-4f066a7d9720

Best regards,
--  
Roland Dreier <rolanddreier@rivian.com>

