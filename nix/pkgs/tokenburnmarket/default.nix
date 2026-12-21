{
  lib,
  buildNpmPackage,
  fetchurl,
  jq,
  makeWrapper,
  nodejs_24,
}:
buildNpmPackage rec {
  pname = "tokenburnmarket";
  version = "0.6.0";
  nodejs = nodejs_24;
  src = fetchurl {
    url = "https://registry.npmjs.org/${pname}/-/${pname}-${version}.tgz";
    hash = "sha256-UepZQt/fFMBTlhsqKK7d9hvNKRGqTwIRlLbUGscW2x0=";
  };
  sourceRoot = "package";
  nativeBuildInputs = [ makeWrapper ];
  postPatch = ''
    ${lib.getExe jq} 'del(.devDependencies, .scripts)' package.json > package.json.new
    mv package.json.new package.json
    cp ${./package-lock.json} package-lock.json
  '';
  npmDepsHash = "sha256-adepRnVNYpdr7Jll4UiJKBqCJiFnI8kPbK1rFNLqmFI=";
  dontNpmBuild = true;
  postInstall = ''
    wrapProgram $out/bin/tokenburnmarket --prefix PATH : ${lib.makeBinPath [ nodejs_24 ]}
  '';
  meta.mainProgram = "tokenburnmarket";
}
