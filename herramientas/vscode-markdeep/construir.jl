#=
construir.jl — genera el instalable de la extensión (markdeep-X.Y.Z.vsix) en esta carpeta

    julia construir.jl
    code --install-extension markdeep-X.Y.Z.vsix

Un .vsix es un zip con un manifiesto (extension.vsixmanifest), los tipos de contenido
([Content_Types].xml) y los ficheros de la extensión en la carpeta extension/. Sin
paquetes de Julia: el zip se hace con el tar del sistema (como empaquetar.jl).
=#

const AQUI = @__DIR__
const PAQ = read(joinpath(AQUI, "package.json"), String)
campo(nombre) = match(Regex("\"$nombre\"\\s*:\\s*\"([^\"]*)\""), PAQ)[1]
const VERSION_EXT, NOMBRE, EDITOR = campo("version"), campo("name"), campo("publisher")
const DESCRIPCION, TITULO = campo("description"), campo("displayName")

function construir()
    tmp = mktempdir()
    ext = joinpath(tmp, "extension")
    mkpath(joinpath(ext, "syntaxes"))
    for f in ("package.json", "language-configuration.json", "README.md")
        cp(joinpath(AQUI, f), joinpath(ext, f))
    end
    for f in readdir(joinpath(AQUI, "syntaxes"))
        cp(joinpath(AQUI, "syntaxes", f), joinpath(ext, "syntaxes", f))
    end
    write(joinpath(tmp, "[Content_Types].xml"), """
        <?xml version="1.0" encoding="utf-8"?>
        <Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
          <Default Extension=".json" ContentType="application/json"/>
          <Default Extension=".md" ContentType="text/markdown"/>
          <Default Extension=".vsixmanifest" ContentType="text/xml"/>
        </Types>
        """)
    write(joinpath(tmp, "extension.vsixmanifest"), """
        <?xml version="1.0" encoding="utf-8"?>
        <PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011" xmlns:d="http://schemas.microsoft.com/developer/vsx-schema-design/2011">
          <Metadata>
            <Identity Language="en-US" Id="$NOMBRE" Version="$VERSION_EXT" Publisher="$EDITOR"/>
            <DisplayName>$TITULO</DisplayName>
            <Description xml:space="preserve">$DESCRIPCION</Description>
            <Categories>Programming Languages</Categories>
            <Properties>
              <Property Id="Microsoft.VisualStudio.Code.Engine" Value="^1.80.0"/>
            </Properties>
          </Metadata>
          <Installation>
            <InstallationTarget Id="Microsoft.VisualStudio.Code"/>
          </Installation>
          <Dependencies/>
          <Assets>
            <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/>
            <Asset Type="Microsoft.VisualStudio.Services.Content.Details" Path="extension/README.md" Addressable="true"/>
          </Assets>
        </PackageManifest>
        """)
    vsix = joinpath(AQUI, "$NOMBRE-$VERSION_EXT.vsix")
    isfile(vsix) && rm(vsix)
    zip = vsix * ".zip"                        # tar decide el formato por la extensión
    if Sys.iswindows()
        tar = joinpath(ENV["SystemRoot"], "System32", "tar.exe")
        run(`$tar -a -c -f $zip -C $tmp "[Content_Types].xml" extension.vsixmanifest extension`)
    else
        cd(() -> run(`zip -r -q $zip "[Content_Types].xml" extension.vsixmanifest extension`), tmp)
    end
    mv(zip, vsix)
    rm(tmp; recursive = true)
    println("Generado ", basename(vsix), ". Instálalo con:  code --install-extension ", basename(vsix))
end

construir()
