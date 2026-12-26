From: Jiang Tianyou <jiangtianyou189@gmail.com>
Date: Sat, 26 Dec 2026 11:47:31 +0000
Subject: [PATCH 1/3] bus: mhi: host: Validate channel event ring indices
 and count
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-bus-mhi-host-bounds-v1-1-d08d61eb9237@gmail.com>
References: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
In-Reply-To: <20261226-bus-mhi-host-bounds-v1-0-d08d61eb9237@gmail.com>
To: mani@kernel.org
Cc: linux-kernel@vger.kernel.org, jeff.hugo@oss.qualcomm.com, 
 linux-arm-msm@vger.kernel.org, mhi@lists.linux.dev
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285650; l=2323;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=C6433OJeZQmkanyPZ0j+f1fUmMD+zZg9vkVnYJsQkEQ=;
 b=4mHoEZxYZtsG2FzVJdPdtRbebKxPvkfpbm3cO4p6z5eRxBRnXPZOW3MkSzCB1vfViz6rTFANB
 IQtAsbsvS/6Bdd0jx6iJI/4RS+OdrQrJH7HWcmDuic12vS9P6J1MpFp
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

parse_config() calls parse_ch_cfg() before parse_ev_cfg(), and neither
function validates config->num_events or ch_cfg->event_ring against
config->num_events.

If a controller configuration specifies an event_ring index greater than
or equal to num_events, later code such as mhi_register_controller(),
mhi_probe(), and mhi_reset_chan() indexes mhi_cntrl->mhi_event[] (and
er_ctxt[]) out of bounds. Similarly, if num_events is zero,
kzalloc_objs() returns ZERO_SIZE_PTR and mhi_register_controller()
dereferences it even for unconfigured channels. Because num is signed
int (assigned from u32 config->num_events), checking num <= 0 also
guards against values above INT_MAX wrapping negative.

Reject num <= 0 in parse_ev_cfg() and validate
ch_cfg->event_ring < config->num_events for all channels in
parse_ch_cfg(). Offload channels cannot be exempted because
mhi_register_controller() and mhi_probe() index
mhi_event[mhi_chan->er_index] unconditionally.

All in-tree MHI controller configurations audited (pci_generic, ath11k,
ath12k/wifi7, qaic) have non-zero num_events and event_ring < num_events.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
 drivers/bus/mhi/host/init.c | 10 ++++++++++
 1 file changed, 10 insertions(+)

diff --git a/drivers/bus/mhi/host/init.c b/drivers/bus/mhi/host/init.c
index fd30508..9e04362 100644
--- a/drivers/bus/mhi/host/init.c
+++ b/drivers/bus/mhi/host/init.c
@@ -697,6 +697,10 @@ static int parse_ev_cfg(struct mhi_controller *mhi_cntrl,
 	int i, num;
 
 	num = config->num_events;
+	if (num <= 0) {
+		dev_err(dev, "No event rings configured\n");
+		return -EINVAL;
+	}
 	mhi_cntrl->total_ev_rings = num;
 	mhi_cntrl->mhi_event = kzalloc_objs(*mhi_cntrl->mhi_event, num);
 	if (!mhi_cntrl->mhi_event)
@@ -822,6 +826,12 @@ static int parse_ch_cfg(struct mhi_controller *mhi_cntrl,
 		mhi_chan->buf_ring.elements = ch_cfg->local_elements;
 		if (!mhi_chan->buf_ring.elements)
 			mhi_chan->buf_ring.elements = mhi_chan->tre_ring.elements;
+		if (ch_cfg->event_ring >= config->num_events) {
+			dev_err(dev,
+				"Event ring %u not available for channel %u\n",
+				ch_cfg->event_ring, chan);
+			goto error_chan_cfg;
+		}
 		mhi_chan->er_index = ch_cfg->event_ring;
 		mhi_chan->dir = ch_cfg->dir;
 

-- 
2.98.0

