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
  version = "0.7.1";
  nodejs = nodejs_24;
  src = fetchurl {
    url = "https://registry.npmjs.org/${pname}/-/${pname}-${version}.tgz";
    hash = "sha256-E9FIhOiQT3YTaoZAsGzIqp+CLrZcZL1ZPcBvudlQC10=";
  };
  sourceRoot = "package";
  nativeBuildInputs = [ makeWrapper ];
  postPatch = ''
    ${lib.getExe jq} 'del(.devDependencies, .scripts)' package.json > package.json.new
    mv package.json.new package.json
    cp ${./package-lock.json} package-lock.json
  '';
  npmDepsHash = "sha256-aaA4/ymVsA8xYyqh2rNDv0bxt57xO4JFTljjK2CFluc=";
  dontNpmBuild = true;
  postInstall = ''
    wrapProgram $out/bin/tokenburnmarket --prefix PATH : ${lib.makeBinPath [ nodejs_24 ]}
  '';
  meta.mainProgram = "tokenburnmarket";
}
