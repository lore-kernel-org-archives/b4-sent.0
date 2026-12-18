From: Roland Dreier <rolanddreier@rivian.com>
Subject: [PATCH v3 0/3] dmaengine: dw-axi-dmac: Fix LLP search, error
 reporting, and error dump
Date: Fri, 18 Dec 2026 18:37:17 +0000
Message-Id: <20261218-dw-axi-fixes-v3-0-0ef4bc58e0d7@rivian.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAF19JWsC/3WNzQ6CMBAGX8X0bE1/oFBPvofx0NJF1kQwLVYM4
 d1t8WA08TjZb2ZnEsAjBLLfzMRDxIBDn0BuN6TpTH8Gii4xEUwozpii7kHNhLTFCQItWqaUqZy
 uBCNJuXlYD8k4nt4c7vYCzZgbedFhGAf/XP9Fnnd/0pFTRqWVXENRKqflwWNE0++a4UpyO4qPL
 Xj9Y4tkG2NLWxpgWtdf9rIsLwbQn8D5AAAA
X-Change-ID: 20261006-dw-axi-fixes-4f066a7d9720
To: Eugeniy Paltsev <Eugeniy.Paltsev@synopsys.com>, 
 Vinod Koul <vkoul@kernel.org>, Frank Li <Frank.Li@kernel.org>
Cc: dmaengine@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Roland Dreier <rolanddreier@rivian.com>, Frank Li <Frank.Li@nxp.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797619052; l=1717;
 i=rolanddreier@rivian.com; s=20260814; h=from:subject:message-id;
 bh=RwKIdU3IKzzvpIm1YjQ7WYvMBtBOwhyPk4AJ/ah0+yY=;
 b=Iqrinocv/TkRCzGCaJabcx4fW/5+gnqXun84EC1WlvEhlrZuLr8FAP6XiVIPLRURETbSgmNej
 C3KG+HNhgN8AGzEDWlFvNv7JZ2UlACUi7jnARV252RX8hTaEM4a547i
X-Developer-Key: i=rolanddreier@rivian.com; a=ed25519;
 pk=C7SBXsDIlarq7BpINqyDL67XV/AGNqNt09NCCpFcExk=
X-Endpoint-Received: by B4 Relay for rolanddreier@rivian.com/20260814 with auth_id=952
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Jia Wang fixed an out-of-bounds read in the LLI dump in commit
e6b49f8016ee ("dmaengine: dw-axi-dmac: Fix LLI dump out-of-bounds access").
The first patch is the same fix for the cyclic LLP search.

Patch 2 reports errors through tx_result for non-cyclic transfers so
memcpy clients can tell when a copy failed partway through. Patch 3
adds the error type and channel registers to the log and limits LLI
dumps to descriptor and programming errors.

Signed-off-by: Roland Dreier <rolanddreier@rivian.com>
---
Changes in v3:
- In patch 2, only update tx_result for non-cyclic transfers. As
  Sashiko pointed out, a cyclic period callback can still be reading
  the result when the error interrupt arrives.
  https://patch.msgid.link/sashiko-outbox-276605@kernel.org
- Link to v2: https://patch.msgid.link/20261218-dw-axi-fixes-v2-0-aab5b5ae0998@rivian.com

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

 drivers/dma/dw-axi-dmac/dw-axi-dmac-platform.c | 59 +++++++++++++++++++++++---
 1 file changed, 53 insertions(+), 6 deletions(-)
---
base-commit: f09bbc0b0bf9dd8cb3145f2d6d4f7a26130f32e0
change-id: 20261006-dw-axi-fixes-4f066a7d9720

Best regards,
--  
Roland Dreier <rolanddreier@rivian.com>

