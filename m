From: Thomas Roos <thomas@roosesweb.de>
Subject: [meta-python][PATCH v2 00/11] Recipes for Home Assistant 2026.12
Date: Wed, 23 Dec 2026 03:01:02 +0100
Message-Id: <20261223-to-meta-python-v2-0-e9ce0caf087a@roosesweb.de>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/03MQQrCMBBG4auEf90BndoEcpXSRRtHO4JJSVJRS
 u8u6sblW7xvQ5GsUuDNhiwPLZoivOHGIMxjvArpGd6AD2yPzEw10V3qSMurzilS51q27Dpnwwm
 NwZLlos8v2A+/Lut0k1A/Sv+3Dtj3N5+IzYd/AAAA
X-Change-ID: 20261222-to-meta-python-5732627576c4
To: openembedded-devel@lists.openembedded.org
Cc: Thomas Roos <thomas@roosesweb.de>, Khem Raj <raj.khem@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991262; l=3845;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=xv9E57h1QtWXCUUSC/VgimCKM4d4pgus9eJ2YC3r6os=;
 b=PIVwuzvZyp2QmWyr72VbVjUG/oGf894N3XCkswycbFWyszWLMgyn3rgo7ImbuhV10IeYBcwkl
 tN9RONLCzZvAfJ4nQqcVpaA7AOGraVpJ4wFP9RWsIbutUJ+Swmk0LRV
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

These recipes are needed for Home Assistant 2026.12.3 in meta-homeassistant
(https://github.com/meta-homeassistant/meta-homeassistant/pull/217), but they
are not specific to it.

- tinycss2 imports webencodings, but did not depend on it.
- pyzipper is a new dependency of xknxproject. It is patched to use pycryptodome,
  so pycryptodomex is not needed any more.
- meteorjson is a fork of orjson, which several packages switched to.
  meteorjson-orjson provides the orjson module on top of it.
- sqlalchemy 2.1 needs a small patch until openembedded-core has Cython 3.3.
- pillow gets WebP support.
- The other recipes are new dependencies.

Tested on qemux86-64: the ptests of pyzipper, dpkt, striprtf, asyncpg and
meteorjson-orjson pass, and so do those of xknxproject, which uses pyzipper and
striprtf. The ptests of Home Assistant, aiortsp, pyrate-limiter and meteorjson
were run with v1 and not repeated; the last three recipes did not change.

Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
Changes in v2:
- Drop python3-pycryptodomex, as asked by Khem. The other users of it that I know
  are in other layers, and I have patches for them as well.
- python3-pyzipper: use pycryptodome, update to 0.4.0, which fixes
  CVE-2026-44722, and update the license.
- python3-pyzipper, python3-dpkt, python3-striprtf, python3-asyncpg,
  python3-meteorjson-orjson: add ptests.
- python3-sqlalchemy: fix the format of the Upstream-Status in the patch.
- Link to v1: https://lore.kernel.org/r/20261222-to-meta-python-v1-0-c8dba9241292@roosesweb.de

To: openembedded-devel@lists.openembedded.org
Cc: Khem Raj <raj.khem@gmail.com>

---
Thomas Roos (11):
      python3-tinycss2: add missing runtime dependency
      python3-meteorjson: add recipe
      python3-meteorjson-orjson: add recipe
      python3-sqlalchemy: upgrade 2.0.54 -> 2.1.10
      python3-dpkt: add recipe
      python3-aiortsp: add recipe
      python3-pyrate-limiter: add recipe
      python3-pyzipper: add recipe
      python3-striprtf: add recipe
      python3-pillow: enable WebP support
      python3-asyncpg: add recipe

 .../include/ptest-packagelists-meta-python.inc     |   8 ++
 .../python/python3-aiortsp_1.4.0.bb                |  19 +++
 .../python/python3-asyncpg/run-ptest               |   4 +
 .../python/python3-asyncpg_0.32.0.bb               |  25 ++++
 .../recipes-devtools/python/python3-dpkt/run-ptest |   3 +
 .../recipes-devtools/python/python3-dpkt_1.9.8.bb  |  15 ++
 .../python/python3-meteorjson-crates.inc           |  62 ++++++++
 .../python3-meteorjson-orjson/test_orjson.py       |  12 ++
 .../python/python3-meteorjson-orjson_0.1.0.bb      |  22 +++
 ...1-Guard-avx512-module-with-x86-target-cfg.patch |  37 +++++
 ...eature-detection-macro-in-pystrref-object.patch |  34 +++++
 ...ep-loads-in-a-64-KiB-worker-thread-after-.patch | 159 +++++++++++++++++++++
 .../python/python3-meteorjson_3.13.0.bb            |  58 ++++++++
 .../python/python3-pillow_13.0.0.bb                |   4 +-
 .../python/python3-pyrate-limiter_4.5.1.bb         |  34 +++++
 ...Use-pycryptodome-instead-of-pycryptodomex.patch | 106 ++++++++++++++
 ...0002-pyproject.toml-only-package-pyzipper.patch |  28 ++++
 .../python/python3-pyzipper/run-ptest              |   4 +
 .../python/python3-pyzipper_0.4.0.bb               |  29 ++++
 .../0001-pyproject.toml-accept-Cython-3.2.patch    |  34 +++++
 ...hemy_2.0.54.bb => python3-sqlalchemy_2.1.10.bb} |   6 +-
 .../python/python3-striprtf_0.0.29.bb              |  13 ++
 .../python/python3-tinycss2_1.5.1.bb               |   2 +
 23 files changed, 715 insertions(+), 3 deletions(-)
---
base-commit: 27c62307166e9d74a45f23c1191cc5757fccee18
change-id: 20261222-to-meta-python-5732627576c4

Best regards,
--  
Thomas Roos <thomas@roosesweb.de>

