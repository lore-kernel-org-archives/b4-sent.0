From: Thomas Roos <thomas@roosesweb.de>
Subject: [meta-virtualization][PATCH 0/3] libkrun: run containers as small
 virtual machines
Date: Thu, 24 Dec 2026 00:34:37 +0100
Message-Id: <20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQ6CMBBA0as0s6ZJKQTTXoWwmMKgo1jMtCVGw
 t2JuvyL93dIJEwJvNpBaOPEawSv6krBeMN4Jc0TeAXW2K62ttULh4eUqLFzF+fCPJnGQKXgJTT
 z+3fqh3+nEu405i/vn5RRbyy54MIfzLzGAY7jBNYh7qSAAAAA
X-Change-ID: 20261224-libkrun-a69799bfd030
To: meta-virtualization@lists.yoctoproject.org
Cc: bruce.ashfield@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798068877; l=1340;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=GQ0ENniTE9UIS5Rl5SMXwoKh1dnX/OSpwMASbCjzgQk=;
 b=GLUCvHu84T0AUUdIgglYHPUhVZh1X35WHLkXdDXlyEZkUKlwc9eMdX9ILjHUF0Q4IgdAzAWoX
 Xk0RymUBOdkBRZuqYf2cYP7ymNW8FHBsdUSwH23R9MDLjO5GYA6dVIt
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series lets crun run each container in a small virtual machine with its
own kernel (krun):

- libkrunfw: the guest kernel as a shared library
- libkrun: the virtual machine monitor, also a library
- crun: a PACKAGECONFIG to use them, off by default

To try it, enable the option, install podman and crun, and run:

  podman run --rm -it --runtime krun alpine uname -r

The user needs access to /dev/kvm.

The versions belong together: crun loads libkrun.so.1, and libkrun 1.19 loads
libkrunfw.so.5. The newer libkrun 2 and libkrunfw 6 do not work with it.

Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
Thomas Roos (3):
      libkrunfw: add recipe
      libkrun: add recipe
      crun: add PACKAGECONFIG for krun

 recipes-containers/crun/crun_git.bb                |   3 +
 recipes-containers/libkrun/libkrun-crates.inc      | 394 +++++++++++++++++++++
 recipes-containers/libkrun/libkrun_1.19.8.bb       |  51 +++
 recipes-containers/libkrunfw/files/run-ptest       |   3 +
 .../libkrunfw/files/test-libkrunfw.c               |  45 +++
 recipes-containers/libkrunfw/libkrunfw_5.6.5.bb    |  86 +++++
 6 files changed, 582 insertions(+)
---
base-commit: 7195b76ca5420c47bbeed5b99174c58c5951a0e2
change-id: 20261224-libkrun-a69799bfd030

Best regards,
--  
Thomas Roos <thomas@roosesweb.de>

