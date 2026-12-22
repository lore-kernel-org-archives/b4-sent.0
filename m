From: Aliaksandr Samatyia <grubian2@gmail.com>
Subject: [PATCH RFC 0/3] kconfig: check fragments before expanding defaults
Date: Tue, 22 Dec 2026 12:50:08 +0200
Message-Id: <20261222-kconfig-fragments-rfc-v5-v1-0-80e5089793c3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQrCMBBFr1Jm7UATrIhbwQO4FRfJdJKO1bQka
 SmU3t1Ul+/x/1shcRROcKlWiDxLkiEUUIcKqDPBM0pbGHStT0prjT0NwYlHF43/cMgJoyOcGyT
 TMOtzTerYQLmPkZ0sv/QD7rcrPP8yTfbFlPfoPrMmMdpoAnW76u0k7xYDLxm27QsO1t0vnwAAA
 A==
X-Change-ID: 20261222-kconfig-fragments-rfc-v5-ca5ee280c145
To: Nathan Chancellor <nathan@kernel.org>, Nicolas Schier <nsc@kernel.org>
Cc: Julian Braha <julianbraha@gmail.com>, linux-kbuild@vger.kernel.org, 
 Aliaksandr Samatyia <grubian2@gmail.com>, Jonathan Corbet <corbet@lwn.net>, 
 Shuah Khan <skhan@linuxfoundation.org>, 
 Randy Dunlap <rdunlap@infradead.org>, 
 Thomas Bogendoerfer <tsbogend@alpha.franken.de>, linux-doc@vger.kernel.org, 
 linux-mips@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=2680; i=grubian2@gmail.com;
 h=from:subject:message-id; bh=39comY30vlb4hmPHtHwGbERAJz7N/rdls9pdszcrVeQ=;
 b=owJ4nJvAy8zAJXbqtMauyecKFzGeVktiyNYKfcpn6Hw46+CC2JbNdv7Sb80Ose+u/Jp4PNpay
 3fVkYQz0353lLIwiHExyIopsvjaSE424eU69229JDPMHFYmkCEMXJwCMBFTC4Y/XFtOXC48+rsh
 970G3+H+ztBvVzQajux6xZU3+YLz0vYbDxj+u7HY8jiprg63ZN2/9ZLwnqhi+QPfS+T4Pbsdqr2
 fvfvDCwDhZ0xB
X-Developer-Key: i=grubian2@gmail.com; a=openpgp;
 fpr=4D3C1993340D0ACEF6AF1903CACB28BA93CE71A2
X-Endpoint-Received: by B4 Relay for grubian2@gmail.com/default with auth_id=1963
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Hi,

Nixpkgs builds kernels from an architecture defconfig and a shared set
of distribution settings. Expanding the defconfig before applying those
settings can freeze a default. For example, if B defaults to A and both
are off in the expanded .config, enabling A later leaves B explicitly
disabled. A fragment applied to the original seed lets B follow A.

This RFC proposes reading a checked fragment in conf before calculating
defaults. For example, put the following in local.config

    CONFIG_NET=y
    ?CONFIG_DUMMY=m

and run

    make KCONFIG_FRAGMENT="$PWD/local.config" defconfig

A missing or unavailable DUMMY produces a warning. A request for NET
that cannot be honored fails the command. The same mechanism works
with olddefconfig, though it cannot recover defaults already expanded
in the input file.

The last patch adds an optional module policy for fragment users.
It prefers modules where possible while leaving boolean defaults alone.
KCONFIG_DEFAULT_MODULES=1 prefers modules. The keep-builtin setting
retains built-in seed values and built-in defaults.

Both modes honor KCONFIG_CONFIG. The MIPS generic defconfig rules
clear KCONFIG_FRAGMENT for the intermediate board probe and apply
the fragment when generating the final configuration.

Would checked fragments be useful in conf, or would you prefer to keep
this in merge_config.sh? Is the optional-request syntax appropriate
for shared fragments? Is the module policy useful upstream?

Thanks for considering the proposal.

Assisted-by: OpenAI Codex
---
Aliaksandr Samatyia (3):
      kconfig: share assignment parsing between configuration readers
      kconfig: check fragment requests against the resolved configuration
      kconfig: allow module defaults when applying a fragment

 Documentation/kbuild/kconfig.rst           |  34 ++++
 arch/mips/Makefile                         |   2 +-
 scripts/kconfig/conf.c                     |  19 +-
 scripts/kconfig/confdata.c                 | 287 +++++++++++++++++++++++------
 scripts/kconfig/expr.h                     |   5 +
 scripts/kconfig/lkc_proto.h                |   1 +
 scripts/kconfig/symbol.c                   |   7 +
 scripts/kconfig/tests/conftest.py          |   4 +-
 scripts/kconfig/tests/fragment/Kconfig     |  38 ++++
 scripts/kconfig/tests/fragment/__init__.py | 123 +++++++++++++
 scripts/kconfig/tests/fragment/config      |   2 +
 11 files changed, 465 insertions(+), 57 deletions(-)
---
base-commit: d21580729e8ba701bf03ba9471c9b1ee42023df3
change-id: 20261222-kconfig-fragments-rfc-v5-ca5ee280c145

Best regards,
--  
Aliaksandr Samatyia <grubian2@gmail.com>

