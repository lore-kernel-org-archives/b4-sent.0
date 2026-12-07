From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH 0/8] nouveau: prep and cleanup patches with no side effects
Date: Mon, 07 Dec 2026 13:28:30 +1000
Message-Id: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MQQqAIBBG4avErBPUxRhdJVqI/dZAWChGEN09a
 fkt3nuoIAsKjd1DGZcUOVKD6TsKm08rlCzNZLVlY7VT6agXfFVhh0/1LIrZuBjAAyxTy86MKPe
 /nOb3/QAf++XWYgAAAA==
X-Change-ID: 20261207-nouveau-cleanups-6617fce68e26
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2088; i=airlied@redhat.com;
 h=from:subject:message-id; bh=3E628ZOASBL7fFmrKchLxIt3CbFJVd/QPI6dKusTMXo=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFifhHjtyYr9qlQtjv11dnPHaoZgPDzVWObjME
 UV00D+AaAiJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYn4QAKCRAMdPNZecSG
 vkXPEACGbxnF0pHvRyxuIsOeO3DFPUl9AUMWbWsz94ODagF9sP1JRt2SO31ibnaTML57ZHABQYz
 QCtFWfmJysYSBLLH+apQteX8KKN32Dllnzj/TqRJIdMqElLppJmWT83xNjA5sESxpb43QHRcPMc
 +aGD5DAWJNvwclD5AdZH/yBIzYJfw9vpCtFzpdhbiRY50VXuvqpPa8WlSrKM2kyLSL1VKJTsLkx
 wMnsYNnkETYlEZ+xEniaFFtiH4Q98gb1lLciOaXnuGPj6LaXEz58mCzjsQ8D772kHO/Tw7zgEWy
 YXt8TMXn7ldOU8TS/fxBKArzcGk/3l7f9SxgQF8Ppm1sgJCg4Qc1ERT0AkrZ6Ji/7PqzBuaElgE
 8BEdDQpSSOP2Qinx0txaFov+Q8D4vSPlGOd0SudwBVd0Nf8R37v4GI+S4koi30j6NFFHX//wSmJ
 BokfEJiL+YX6z+1hK3DGMniLQOkPO93zoqKSKtLCq075LYMubc9Zj0sJdgLPWXWVrKmaC+Y01v0
 GEg3WqpBvUPRyuFtJdXHecJuSyvYqqTRB1/3U1Yk1PlVSxG6q2e/S8Chsfs5hTLiQNxMTCIQ653
 uPFu5YD3kDjXd1DFiKfwBMc1z7E5T4ju436BK6BHnGEVjSwl0qPV37yUPjeragL3gu57hMW9Db3
 HqBmz7AYwEPviFQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

I'm not sure about upstreaming all of spark support, but I will
at least start to pave the way.

This is the first set of patches that shouldn't have any
behavioural changes on current systems that r535/r570 support.

It just cleans up a bit of the libos log entry code,
adds memory typing to a bunch of vmm/fifo/gr/disp code,
and cleans up some of mctp.

---
Dave Airlie (8):
      nouveau/gsp: refactor libos entry handling for r535.
      nouveau/gsp: make libos init per-gsp version.
      nouveau/gsp: refactor the chan allocation arguments into a struct
      nouveau/gsp: add non-vram support to the vmm/gr handling
      nouveau/gsp: fifo/gr: add memory targets to the fifo channel setup
      nouveau/gsp: disp: add non-vram memory target support
      nouveau/nvkm: move mctp definitions to a shared file.
      nouveau/fsp: set mctp version 1.

 drivers/gpu/drm/nouveau/include/nvkm/core/mctp.h   | 60 +++++++++++++++++++
 drivers/gpu/drm/nouveau/nvkm/engine/fifo/chan.c    | 12 ++--
 drivers/gpu/drm/nouveau/nvkm/subdev/fsp/gh100.c    | 58 +-----------------
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c | 18 ++++--
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/fifo.c | 62 +++++++++++--------
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c   | 26 ++++++--
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gsp.c  | 70 ++++++++++------------
 .../nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h    |  2 +
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c  | 19 +++++-
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r570/fifo.c | 43 +++++++------
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r570/gr.c   | 20 +++++--
 .../gpu/drm/nouveau/nvkm/subdev/gsp/rm/r570/gsp.c  | 67 +++++++++++++++++++++
 .../drm/nouveau/nvkm/subdev/gsp/rm/r570/nvrm/gsp.h | 23 +++++++
 drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/rm.h    | 35 ++++++++++-
 14 files changed, 348 insertions(+), 167 deletions(-)
---
base-commit: 292ac9b693fa0ccb541abb54c60a8507507ce364
change-id: 20261207-nouveau-cleanups-6617fce68e26

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

