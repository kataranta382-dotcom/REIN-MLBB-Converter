# REIN iOS shader drop folder

Place replacement Unity shader bundles in this folder. The iOS build and the private-runtime source check copy these files over the matching files in `ios/Runtime/app/ios_shaders/` **before** the UnityFS bundle audit and native Metal shader scan.

Supported exact filenames:

- `ShaderVariants.unity3d`
- `ShaderVariants_add.unity3d`
- `ShaderVariantsInBattle.unity3d`

You may replace one bundle or several. Leave the other files out to keep their verified versions from the base runtime. Do not upload a shader-only ZIP as `REIN-runtime.zip`; add the extracted `.unity3d` files here instead.

Every override is copied into the app's bundled runtime for the IPA build, then checked by the existing bundle-integrity and Metal compatibility audits. A failed audit blocks the build. To update shaders, upload/replace the files in this folder on the feature branch; the normal iOS build workflow will include them automatically.
