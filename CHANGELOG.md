# Changelog

## [0.9.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.5...v0.9.0) (2027-01-02)


### Features

* oil.nvim integration ([#46](https://github.com/nosduco/remote-sshfs.nvim/issues/46)) ([8885198](https://github.com/nosduco/remote-sshfs.nvim/commit/888519897fe6d232fea531e216da5ecbc91a0b03))
* search the current directory inside the mount ([#108](https://github.com/nosduco/remote-sshfs.nvim/issues/108)) ([c8a510b](https://github.com/nosduco/remote-sshfs.nvim/commit/c8a510b1aac7d21a41e45eada865523d193910e5))
* support windows through sshfs-win ([#111](https://github.com/nosduco/remote-sshfs.nvim/issues/111)) ([b2a8c6f](https://github.com/nosduco/remote-sshfs.nvim/commit/b2a8c6f1177e0fbf558c642e3940ab8832428b65))


### Bug Fixes

* wait for the mount before reporting a connection ([#110](https://github.com/nosduco/remote-sshfs.nvim/issues/110)) ([b0ddb1d](https://github.com/nosduco/remote-sshfs.nvim/commit/b0ddb1db08828d59e37fffd35419d3f5f59aa8e7))


### CI/CD

* mount a real server on linux, macos and windows ([#112](https://github.com/nosduco/remote-sshfs.nvim/issues/112)) ([173f259](https://github.com/nosduco/remote-sshfs.nvim/commit/173f25967f7333c05cba2de0fadf841f3189a0a1))

## [0.8.5](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.4...v0.8.5) (2027-01-02)


### Bug Fixes

* show why a connection failed, and only when it did ([#107](https://github.com/nosduco/remote-sshfs.nvim/issues/107)) ([22ac38a](https://github.com/nosduco/remote-sshfs.nvim/commit/22ac38a0870b46923fffebebdddce30cbf08fef9))


### CI/CD

* move to the maintained release-please action ([#102](https://github.com/nosduco/remote-sshfs.nvim/issues/102)) ([f93f590](https://github.com/nosduco/remote-sshfs.nvim/commit/f93f590627b787d61808d327fb56c538aed0ecbf))
* report the checks of release pull requests ([#106](https://github.com/nosduco/remote-sshfs.nvim/issues/106)) ([abc40f0](https://github.com/nosduco/remote-sshfs.nvim/commit/abc40f00bf83f793f51f7d8a06907a96ef1b3f53))
* run the checks on release pull requests ([#105](https://github.com/nosduco/remote-sshfs.nvim/issues/105)) ([477932f](https://github.com/nosduco/remote-sshfs.nvim/commit/477932f5623c70456f6b4d6ef20033e028d771ed))
* update the checks and stop waiting for package lists ([#101](https://github.com/nosduco/remote-sshfs.nvim/issues/101)) ([1edcb93](https://github.com/nosduco/remote-sshfs.nvim/commit/1edcb93840315d9af788ef7a6f2b7e5d6049201b))

## [0.8.4](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.3...v0.8.4) (2027-01-02)


### Bug Fixes

* do not report a failed connection after a disconnect ([#98](https://github.com/nosduco/remote-sshfs.nvim/issues/98)) ([60937ae](https://github.com/nosduco/remote-sshfs.nvim/commit/60937aeb4caa99b14ffa8653225bca5115469180))
* log output that contains a percent sign ([#94](https://github.com/nosduco/remote-sshfs.nvim/issues/94)) ([fbb37b5](https://github.com/nosduco/remote-sshfs.nvim/commit/fbb37b5f65a4e8a3dce4e7197a9ecf67b6a7bd9d))
* read ssh configs the way ssh does ([#95](https://github.com/nosduco/remote-sshfs.nvim/issues/95)) ([f3b93bf](https://github.com/nosduco/remote-sshfs.nvim/commit/f3b93bff5c2c690602534c64801e700ec2d9f4b2))
* read the host key without blocking the editor ([#92](https://github.com/nosduco/remote-sshfs.nvim/issues/92)) ([560cc1f](https://github.com/nosduco/remote-sshfs.nvim/commit/560cc1f8d8196e2a126b570717770dec58350bc8))
* remove the mount folder on disconnect when clean_mount_folders is set ([#99](https://github.com/nosduco/remote-sshfs.nvim/issues/99)) ([10b65c7](https://github.com/nosduco/remote-sshfs.nvim/commit/10b65c7067e910436701205532a80fe07f1321ef))
* report a connection only once the host is mounted ([#100](https://github.com/nosduco/remote-sshfs.nvim/issues/100)) ([24affa5](https://github.com/nosduco/remote-sshfs.nvim/commit/24affa5340609dd59f2ea983084b9852f54533d6))
* search with the user and port of the connection ([#93](https://github.com/nosduco/remote-sshfs.nvim/issues/93)) ([e34716d](https://github.com/nosduco/remote-sshfs.nvim/commit/e34716d29e752f063223e44dad83c4b21c634e12))

## [0.8.3](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.2...v0.8.3) (2027-01-02)


### Bug Fixes

* accept the live grep query as a list in fzf-lua ([#91](https://github.com/nosduco/remote-sshfs.nvim/issues/91)) ([410592f](https://github.com/nosduco/remote-sshfs.nvim/commit/410592fde36eb023f63bad8d4185563ec234dc42))
* apply the same search options in every picker ([#85](https://github.com/nosduco/remote-sshfs.nvim/issues/85)) ([b580df5](https://github.com/nosduco/remote-sshfs.nvim/commit/b580df5965099e7b8dd3273244545084c1ac7115))
* keep the telescope picker open when no host matches ([#86](https://github.com/nosduco/remote-sshfs.nvim/issues/86)) ([7b7a1b4](https://github.com/nosduco/remote-sshfs.nvim/commit/7b7a1b4c42b9b390e476f18f7f9035ac946f1b7d))
* quote the search text sent to the remote host ([#88](https://github.com/nosduco/remote-sshfs.nvim/issues/88)) ([5bf7200](https://github.com/nosduco/remote-sshfs.nvim/commit/5bf72008e91b8a090eff8e72c8049971dc6ccab1))
* search the mounted folder instead of the remote home ([#90](https://github.com/nosduco/remote-sshfs.nvim/issues/90)) ([07d6512](https://github.com/nosduco/remote-sshfs.nvim/commit/07d651271c064113104440a7838c24aa9dea5a9b))
* use the ssh config of a host typed in RemoteSSHFSConnect ([#87](https://github.com/nosduco/remote-sshfs.nvim/issues/87)) ([0c4d9e9](https://github.com/nosduco/remote-sshfs.nvim/commit/0c4d9e9e7872e0d19bc80b21c231885441a6e3e7))

## [0.8.2](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.1...v0.8.2) (2027-01-01)


### Bug Fixes

* ignore mounts from other sessions when detecting the connection ([#79](https://github.com/nosduco/remote-sshfs.nvim/issues/79)) ([ce3a071](https://github.com/nosduco/remote-sshfs.nvim/commit/ce3a0714b999cc15f8b46cae248766b56626b583))
* keep track of the connection when sshfs runs in the background ([#81](https://github.com/nosduco/remote-sshfs.nvim/issues/81)) ([01751cd](https://github.com/nosduco/remote-sshfs.nvim/commit/01751cdd7d3a903a7ca0d6bddbbc8bc42d8135f0))
* read the host key through ssh when the host is behind a proxy ([#83](https://github.com/nosduco/remote-sshfs.nvim/issues/83)) ([087fe36](https://github.com/nosduco/remote-sshfs.nvim/commit/087fe36302a582a76f3c027166560641d9871492))
* return to the previous directory when disconnecting ([#80](https://github.com/nosduco/remote-sshfs.nvim/issues/80)) ([a5828e5](https://github.com/nosduco/remote-sshfs.nvim/commit/a5828e5b71374684c7a91ded956852e8aa23bd9c))
* store the host key that was confirmed ([#82](https://github.com/nosduco/remote-sshfs.nvim/issues/82)) ([714822b](https://github.com/nosduco/remote-sshfs.nvim/commit/714822b50c4b7515007fa0cde711fe84ba682f1e))

## [0.8.1](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.8.0...v0.8.1) (2027-01-01)


### Bug Fixes

* detect the connection when ssh reuses a control master ([#77](https://github.com/nosduco/remote-sshfs.nvim/issues/77)) ([7e3883a](https://github.com/nosduco/remote-sshfs.nvim/commit/7e3883a5148291260c503f5a28b83bb446b04091))
* disconnect without fusermount by trying fusermount3 and umount ([#76](https://github.com/nosduco/remote-sshfs.nvim/issues/76)) ([499a1ab](https://github.com/nosduco/remote-sshfs.nvim/commit/499a1ab3b444121151c505991c366c1609ff0f76))

## [0.8.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.7.2...v0.8.0) (2027-01-01)


### Features

* add ability to set Path option in .sshconfig ([#58](https://github.com/nosduco/remote-sshfs.nvim/issues/58)) ([0950e86](https://github.com/nosduco/remote-sshfs.nvim/commit/0950e866212f317b3eb4726b65a4a79c36868bbc))
* add fzf-lua picker support ([7a12a16](https://github.com/nosduco/remote-sshfs.nvim/commit/7a12a1677bbe96ca98f0c713448ac1f518ba09b7))
* add snacks.nvim picker support ([22ed766](https://github.com/nosduco/remote-sshfs.nvim/commit/22ed7669d55ee9ca61f0c0fda343cb95f9d07da0))


### Bug Fixes

* name by default instead of hostname in config parsing [#59](https://github.com/nosduco/remote-sshfs.nvim/issues/59) ([62e3921](https://github.com/nosduco/remote-sshfs.nvim/commit/62e39217263ba03d95628614cb607aa4d3c21b91))
* resolve luacheck and stylua CI failures ([#75](https://github.com/nosduco/remote-sshfs.nvim/issues/75)) ([f21162c](https://github.com/nosduco/remote-sshfs.nvim/commit/f21162cbd2e41ce9287906eb704393968c1e4b56))
* skip ssh-keyscan banner lines and trim ssh config values ([#71](https://github.com/nosduco/remote-sshfs.nvim/issues/71)) ([2f4b2b0](https://github.com/nosduco/remote-sshfs.nvim/commit/2f4b2b0296f198307c22286e8b0250e6398af8fb))
* **snacks:** set preview buffer modifiable before writing ([#72](https://github.com/nosduco/remote-sshfs.nvim/issues/72)) ([8443aad](https://github.com/nosduco/remote-sshfs.nvim/commit/8443aad5686d1fb0efad6b0699b418b1c21f28a7))


### Performance

* read the ssh hosts on first use, fix the snacks pickers ([#74](https://github.com/nosduco/remote-sshfs.nvim/issues/74)) ([8f5e6d8](https://github.com/nosduco/remote-sshfs.nvim/commit/8f5e6d888b84b8aabb2df0341aed7363780cabc8))

## [0.7.2](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.7.1...v0.7.2) (2025-08-20)


### Miscellaneous Tasks

* fix linting ([625ff29](https://github.com/nosduco/remote-sshfs.nvim/commit/625ff29c6d9b2f8c173d571f1bd2e18c138d14b5))

## [0.7.1](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.7.0...v0.7.1) (2025-08-14)


### Bug Fixes

* host verification on custom ssh port ([d78933a](https://github.com/nosduco/remote-sshfs.nvim/commit/d78933aa69dc44a15386ff25a91b2908d49fc363))

## [0.7.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.6.0...v0.7.0) (2025-08-07)


### Features

* add on_connect_success callback to be used in config ([#54](https://github.com/nosduco/remote-sshfs.nvim/issues/54)) ([a2f3f14](https://github.com/nosduco/remote-sshfs.nvim/commit/a2f3f144ee1b594d40414ddfbfba2be69198da7a))
* add SSH known hosts prompt handling ([#55](https://github.com/nosduco/remote-sshfs.nvim/issues/55)) ([7ba04a9](https://github.com/nosduco/remote-sshfs.nvim/commit/7ba04a9a26c59d2871012bd610bc333cb2a6cb98))


### Bug Fixes

* expose config via lua ([#56](https://github.com/nosduco/remote-sshfs.nvim/issues/56)) ([efd9d2a](https://github.com/nosduco/remote-sshfs.nvim/commit/efd9d2a477d1ba59829fe3e8d2001f1449362088))

## [0.6.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.5.0...v0.6.0) (2025-07-31)


### Features

* change sorter to get_fzy_sorter() ([#51](https://github.com/nosduco/remote-sshfs.nvim/issues/51)) ([ee63d7c](https://github.com/nosduco/remote-sshfs.nvim/commit/ee63d7c09128659c9e18bfb744a6e47b927be7d1))


### Bug Fixes

* go back to normal mode when connect ([#52](https://github.com/nosduco/remote-sshfs.nvim/issues/52)) ([9f97150](https://github.com/nosduco/remote-sshfs.nvim/commit/9f9715077788195213b640518f8a2cde48149d86))

## [0.5.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.4.0...v0.5.0) (2025-05-29)


### Features

* nvchad statusline integration ([#45](https://github.com/nosduco/remote-sshfs.nvim/issues/45)) ([1307b36](https://github.com/nosduco/remote-sshfs.nvim/commit/1307b3645af5ce60b9e42f06d27eb5a1fab18fc7))


### Testing

* add initial tests ([#43](https://github.com/nosduco/remote-sshfs.nvim/issues/43)) ([8ab99f5](https://github.com/nosduco/remote-sshfs.nvim/commit/8ab99f5371723fc4d41ceba538116b947b29fae2))

## [0.4.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.6...v0.4.0) (2025-05-20)


### Features

* ssh config parsing via ssh -G ([#41](https://github.com/nosduco/remote-sshfs.nvim/issues/41)) ([606c4ca](https://github.com/nosduco/remote-sshfs.nvim/commit/606c4cada3908ad4b7d24e1118e787876e8d55cd))


### Performance

* various performance fixes ([#40](https://github.com/nosduco/remote-sshfs.nvim/issues/40)) ([827a8f3](https://github.com/nosduco/remote-sshfs.nvim/commit/827a8f387c2ddb17ff9031415af4f46b8cf1db46))


### Refactor

* command builder + checkhealth implementation ([#38](https://github.com/nosduco/remote-sshfs.nvim/issues/38)) ([e66bb52](https://github.com/nosduco/remote-sshfs.nvim/commit/e66bb5204b8ddc7b347f483f7da227214effc6df))
* select input prompts, autocomplete on hosts for :RemoteSSHFSConnect ([#42](https://github.com/nosduco/remote-sshfs.nvim/issues/42)) ([334f141](https://github.com/nosduco/remote-sshfs.nvim/commit/334f1419e5c9004f4eb300c085abb58b94781ecb))

## [0.3.6](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.5...v0.3.6) (2025-05-18)


### Bug Fixes

* rename enable to enabled to fix mismatched config option for logging ([#36](https://github.com/nosduco/remote-sshfs.nvim/issues/36)) ([a1bea01](https://github.com/nosduco/remote-sshfs.nvim/commit/a1bea018c1b43ca8cc8a6e9adc4128e07610fd34))

## [0.3.5](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.4...v0.3.5) (2025-03-28)


### Bug Fixes

* fix keybinds example in README ([#32](https://github.com/nosduco/remote-sshfs.nvim/issues/32)) ([e047b63](https://github.com/nosduco/remote-sshfs.nvim/commit/e047b6340653538efa57a8164cdcb1f729325689))

## [0.3.4](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.3...v0.3.4) (2024-08-29)


### Bug Fixes

* ensure insert mode on confirm inputs [#28](https://github.com/nosduco/remote-sshfs.nvim/issues/28) ([c66f203](https://github.com/nosduco/remote-sshfs.nvim/commit/c66f2032bacf9c3cc5365d4e157a68876dbbb9ab))

## [0.3.3](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.2...v0.3.3) (2024-06-11)


### Bug Fixes

* remove local user fallback ([#25](https://github.com/nosduco/remote-sshfs.nvim/issues/25)) ([b133f5f](https://github.com/nosduco/remote-sshfs.nvim/commit/b133f5f4262a92a7ce1b867abaf511cf22eccea7))

## [0.3.2](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.1...v0.3.2) (2024-05-25)


### Bug Fixes

* ssh config hosts with multiple hostnames [#11](https://github.com/nosduco/remote-sshfs.nvim/issues/11) ([f1c0af4](https://github.com/nosduco/remote-sshfs.nvim/commit/f1c0af44362ebf475ee01a13377a42b17b348df7))

## [0.3.1](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.3.0...v0.3.1) (2024-01-08)


### Bug Fixes

* empty argument processing for :RemoveSSHFSConnect command. fixes [#16](https://github.com/nosduco/remote-sshfs.nvim/issues/16) ([e11dd19](https://github.com/nosduco/remote-sshfs.nvim/commit/e11dd19c2ecf9881022429d1bca08d9bfd95c6c6))

## [0.3.0](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.2.3...v0.3.0) (2023-12-09)


### Features

* add argument to RemoteSSHFSConnect command to directly connect on user, host, path, and port ([#14](https://github.com/nosduco/remote-sshfs.nvim/issues/14)) ([3cebc71](https://github.com/nosduco/remote-sshfs.nvim/commit/3cebc7140ecb56aa613e66e8404a30d31f618b2e))

## [0.2.3](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.2.2...v0.2.3) (2023-12-07)


### Bug Fixes

* pass opts through api layer to telescope extension. [#6](https://github.com/nosduco/remote-sshfs.nvim/issues/6) ([6104abf](https://github.com/nosduco/remote-sshfs.nvim/commit/6104abf11fc891d89ac62f1a972d04d3641b9f96))

## [0.2.2](https://github.com/nosduco/remote-sshfs.nvim/compare/v0.2.1...v0.2.2) (2023-12-07)


### Bug Fixes

* error if ssh config is not readable or does not exist. [#5](https://github.com/nosduco/remote-sshfs.nvim/issues/5) ([ad6a015](https://github.com/nosduco/remote-sshfs.nvim/commit/ad6a015de9ed066e87c80431b77d64e560070330))
* remove hard-coded remote /home directory ([#10](https://github.com/nosduco/remote-sshfs.nvim/issues/10)) ([29908ca](https://github.com/nosduco/remote-sshfs.nvim/commit/29908ca45ebff903d6a0a944acbed0674fbe767d))


### CI/CD

* add release workflow ([1180cdf](https://github.com/nosduco/remote-sshfs.nvim/commit/1180cdf665404c4ec7a766ac6d0457b42e688376))
