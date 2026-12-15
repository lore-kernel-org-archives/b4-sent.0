From: Dave Airlie <airlied@redhat.com>
Subject: [PATCH 0/4] drm/nouveau: avoid waking up on vulkan userspace
 probes.
Date: Tue, 15 Dec 2026 16:13:55 +1000
Message-Id: <20261215-nouveau-no-wake-v1-0-f498cc90a688@redhat.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x2MQQqAIBQFrxJ/nZBmLbpKtNB81SfQUKwgunvSa
 pjFzEMJkZFoqB6KODlx8EVkXdG8Gb9CsCtOqlG9VLITPuQTJheKy+wQWloLq+G6pqVSHREL3/9
 xnN73A3armN1hAAAA
X-Change-ID: 20261215-nouveau-no-wake-41bbeb4ed503
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1929; i=airlied@redhat.com;
 h=from:subject:message-id; bh=EUXhVfFm+RWB4C4TOkmEzKqsGATTF531FSvbhx1qS4Y=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrINqnBAfnE9aXjzuiLHp5RwaLduiXjRJ2HOVm2
 OU7ZcG0fumJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayDapwAKCRAMdPNZecSG
 vo81D/0fBZRsvsGnl7Zl6vG+dRD2AusXDQlCw6yaEOdwomW4+A9VXNzA95tMPzujq/ZnhsSDgTB
 m/tF60fblSGgbN/rq6S6raQGcpG+qUqTSAnNCZRQXz0KYrSEBjvMiZ3KjFKdnSKrWbot1eC+Aaj
 6gZPZ3RIxxwxJjfRCvGGPCOrT/vdo4veqJ/9ZaVValn2pQ2xqtmNT23iHW+eIUFY/XcVdZQrpdK
 xEiPLkINR0jlX2P4aZV46HwE3mVDzueS1VmNEzb4iub9o0qajt2V/YuOScZxHkNQbUIj+sA9eSC
 15GXbCPsKt3HGI21u7Pz9r3UAxAS7zB5ynq1K8Mv4UAIIs+RLnAyWcmBOxEfV3B5TqAjMCrJj9p
 LJEp2mvTq5nMWjofpZQCTq+DNhUHCuH7pTAfIDYcfnXwUnmrJrkhoNeRWsSHKe6d9Q7pjYDTfPh
 BWQ7k1Ekq6is79m4GZLLI4D+f+6BwE0Qbh0oiz4mjT1db0CrBLU2jcPe9OUWoiWT7NgIeOUiHXT
 x2n6SPE4o8u48xF/FlAY9zpKXS22v4+EyrFEBV+zv4Uga4DuNWmp2lqpkeoOILvFommzA+tMxoY
 InGQFy8K9Whynn2fYVGzkinnORv5XcmpRSdlfwMdO40qs8rB2ph2ResyRevJInSV7RBF3gSATHs
 lap6A8rrkP+/JZQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

At the moment when gtk starts an app even on the primary intel GPU
with a secondary NVIDIA, it has to wake the GPU up which can take
seconds.

The purpose of this series is to put in place lazy instantation of
some things and provide a new API to allow userspace vulkan probes
to occur without waking up the GPU.

This removes the device wake up from open and a number of ioctls,
and provides a new uAPI addition to probe for supported classes
without waking up the GPU.

The userspace to take advantage of this is:
https://gitlab.freedesktop.org/airlied/mesa/-/commits/nvk-no-wake

Dave.

---
Dave Airlie (4):
      drm/nouveau/fifo: add nvkm_fifo_engine_sclass_get()
      drm/nouveau/abi16: return engine classes from the device sclass query
      drm/nouveau: add a separate lock class for internal drm client.
      drm/nouveau: make open/ioctl not always wake card up.

 drivers/gpu/drm/nouveau/include/nvif/ioctl.h       |   3 +
 drivers/gpu/drm/nouveau/include/nvkm/engine/fifo.h |   4 +
 drivers/gpu/drm/nouveau/nouveau_abi16.c            | 124 +++++++++++++++------
 drivers/gpu/drm/nouveau/nouveau_abi16.h            |   2 +-
 drivers/gpu/drm/nouveau/nouveau_drm.c              | 117 ++++++++++++-------
 drivers/gpu/drm/nouveau/nouveau_drv.h              |  72 +++++++++---
 drivers/gpu/drm/nouveau/nouveau_exec.c             |   4 +-
 drivers/gpu/drm/nouveau/nouveau_gem.c              |   6 +-
 drivers/gpu/drm/nouveau/nouveau_sched.c            |   2 +-
 drivers/gpu/drm/nouveau/nouveau_uvmm.c             |  55 +++++----
 drivers/gpu/drm/nouveau/nouveau_uvmm.h             |  10 ++
 drivers/gpu/drm/nouveau/nvkm/engine/fifo/base.c    |  86 ++++++++++++++
 12 files changed, 371 insertions(+), 114 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261215-nouveau-no-wake-41bbeb4ed503

Best regards,
-- 
Dave Airlie <airlied@redhat.com>

