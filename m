From: =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
Subject: [PATCH v2 0/2] EDITME: cover title for
 kernel-fix-atomisp-remove-redumdamt-return
Date: Sun, 27 Dec 2026 15:28:16 +0100
Message-Id: <20261227-kernel-fix-atomisp-remove-redumdamt-return-v2-0-da81acff33b4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAIAgMWsC/52OTQ6CMBBGr0K6tsY2hh9X3sOwGNoBRmlL2tJoC
 He34A1czbzkm3nfygJ6wsBuxco8JgrkbAZ5KpgawQ7ISWdm8iJLIaXgL/QWJ97Tm0N0hsLMPRq
 XMA+9GA0m5i0u3nKs4SprrDqQJcsPZ4/57JA92h+HpXuiirthT4wUovOfo00Se+4vcRJccGhU0
 4PQZdX198EATWflDGu3bfsCshDOWPYAAAA=
X-Change-ID: 20261221-kernel-fix-atomisp-remove-redumdamt-return-e8a428e7ba26
To: Andy Shevchenko <andy@kernel.org>, Hans de Goede <hansg@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Sakari Ailus <sakari.ailus@linux.intel.com>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-kernel@vger.kernel.org, linux-media@vger.kernel.org, 
 linux-staging@lists.linux.dev, 
 =?utf-8?q?Jessica_H=C3=B6ck?= <thedirtypanda001@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798381706; l=2586;
 i=thedirtypanda001@gmail.com; h=from:subject:message-id;
 bh=XOvipDS0GJhOV/ywjFM4ffAiXsqA7hxUzrjlZoCoc7k=;
 b=3dpmYG75PwPaiCxmv/wpW5ZMK7dF8I1lQzD69OJ86yWctzQeWaTsHOpjpqiY+qz9Z38ovTRtE
 MT7l1IKvfVQBqJBZ3edfrelDzdP2A2LWlqq2bK9/B5HCkxW0+Vyd34p
X-Developer-Key: i=thedirtypanda001@gmail.com; a=ed25519;
 pk=r3RWSQDcZ1ZPSZzOZaryoWMxxfJPBDViV6zfaRNeO6Q=
X-Endpoint-Received: by B4 Relay for thedirtypanda001@gmail.com/default with auth_id=1840
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Jessica Höck <thedirtypanda001@gmail.com>
---
Changes in v2:
- EDITME: describe what is new in this series revision.
- EDITME: use bulletpoints and terse descriptions.
- Link to v1: https://patch.msgid.link/20261221-kernel-fix-atomisp-remove-redumdamt-return-v1-1-a9c9fa1d67bf@gmail.com

To: Andy Shevchenko <andy@kernel.org>
To: Hans de Goede <hansg@kernel.org>
To: Mauro Carvalho Chehab <mchehab@kernel.org>
To: Sakari Ailus <sakari.ailus@linux.intel.com>
To: Greg Kroah-Hartman <gregkh@linuxfoundation.org>
Cc: linux-media@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: linux-staging@lists.linux.dev

---
Jessica Höck (2):
      staging: media: atomisp: remove unnecessary return statements
      staging: media: atomisp: remove unnecessary return statements in host helpers

 .../pci/hive_isp_css_common/host/event_fifo_private.h        |  1 -
 .../atomisp/pci/hive_isp_css_common/host/fifo_monitor.c      |  5 -----
 .../pci/hive_isp_css_common/host/fifo_monitor_private.h      |  3 ---
 .../atomisp/pci/hive_isp_css_common/host/gp_device_private.h |  1 -
 .../atomisp/pci/hive_isp_css_common/host/gpio_private.h      |  1 -
 .../atomisp/pci/hive_isp_css_common/host/input_formatter.c   |  8 --------
 .../pci/hive_isp_css_common/host/input_formatter_private.h   |  1 -
 .../staging/media/atomisp/pci/hive_isp_css_common/host/irq.c | 12 ------------
 .../media/atomisp/pci/hive_isp_css_common/host/irq_private.h |  1 -
 .../staging/media/atomisp/pci/hive_isp_css_common/host/isp.c |  1 -
 .../media/atomisp/pci/hive_isp_css_common/host/isp_private.h |  2 --
 .../staging/media/atomisp/pci/hive_isp_css_common/host/mmu.c |  2 --
 .../media/atomisp/pci/hive_isp_css_common/host/sp_private.h  |  8 --------
 drivers/staging/media/atomisp/pci/hmm/hmm_bo.c               |  2 --
 .../staging/media/atomisp/pci/runtime/binary/src/binary.c    |  1 -
 drivers/staging/media/atomisp/pci/runtime/bufq/src/bufq.c    |  1 -
 .../media/atomisp/pci/runtime/debug/src/ia_css_debug.c       |  7 -------
 drivers/staging/media/atomisp/pci/runtime/frame/src/frame.c  |  4 ----
 drivers/staging/media/atomisp/pci/runtime/ifmtr/src/ifmtr.c  |  2 --
 drivers/staging/media/atomisp/pci/runtime/isys/src/rx.c      |  7 -------
 drivers/staging/media/atomisp/pci/sh_css.c                   |  4 ----
 21 files changed, 74 deletions(-)
---
base-commit: 56a798102047d888d67c291556c659daff140593
change-id: 20261221-kernel-fix-atomisp-remove-redumdamt-return-e8a428e7ba26

Best regards,
--  
Jessica Höck <thedirtypanda001@gmail.com>

