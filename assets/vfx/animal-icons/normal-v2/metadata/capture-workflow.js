(async function(names) {
 const studio="ea2f30ee-ecd2-4327-96db-aa1729ba3c44";
 const root="E:/Projects/BeeGame/assets/vfx/animal-icons/normal-v2";
 for (const name of names) {
  const code='local f=workspace.__CodexAnimalIconCapture local old=f:FindFirstChild("CaptureModel") if old then old:Destroy() end local m=game.ReplicatedStorage.Assets.Animals.Normal['+JSON.stringify(name)+']:Clone() m.Name="CaptureModel" local parts={} for _,v in m:GetDescendants() do if v:IsA("BasePart") then v.Anchored=true;v.CanCollide=false elseif v:IsA("BaseScript") then v.Disabled=true end if v:IsA("MeshPart") then table.insert(parts,{name=v.Name,mesh=v.MeshId}) end end local cf,s=m:GetBoundingBox() m:PivotTo(m:GetPivot()+Vector3.new(0,10000,0)-cf.Position) m.Parent=f local failures={} game:GetService("ContentProvider"):PreloadAsync({m},function(id,status) if status~=Enum.AssetFetchStatus.Success then table.insert(failures,{id=id,status=tostring(status)}) end end) for _,v in m:GetDescendants() do if v:IsA("Bone") then v:Destroy() end end task.wait(3) return game:GetService("HttpService"):JSONEncode({name='+JSON.stringify(name)+',size={s.X,s.Y,s.Z},parts=parts,failures=failures})';
  const r=await tools.mcp__Roblox_Studio__execute_luau({studio_id:studio,datamodel_type:"Edit",code});
  if(r.isError)throw new Error(JSON.stringify(r));
  const meta=JSON.parse(r.content.find(c=>c.type==="text").text);
  if(meta.failures?.length) {text({name,textureWarnings:meta.failures});}
  const d=Math.max(...meta.size)*1.12;
  let patch="*** Begin Patch\n";
  const shots=[["side",[d,10000+d*.30,-d*.32]],["back",[-d*.45,10000+d*.75,d]],["primary",[-d*.268,10000+d*.30,-d]]];
  let primary;
  for(const [view,camera_position]of shots){
   const shot=await tools.mcp__Roblox_Studio__screen_capture({studio_id:studio,capture_id:name+"_"+view,camera_position,look_at_position:[0,10000,0]});
   const content=shot.content?.find(c=>c.type==="image");
   if(!content)throw new Error("No screenshot for "+name+" "+view);
   if(view==="primary")primary=content;
   patch+="*** Add File: "+root+"/refs/"+name+"-"+view+".b64\n+"+content.data+"\n";
  }
  patch+="*** Add File: "+root+"/metadata/"+name+"-source.json\n+"+JSON.stringify(meta)+"\n*** End Patch";
  const saved=await tools.apply_patch(patch);if(saved?.isError)throw new Error(JSON.stringify(saved));
  const cmd="Get-ChildItem -LiteralPath '"+root+"/refs' -Filter '"+name+"-*.b64' | ForEach-Object { [System.IO.File]::WriteAllBytes([System.IO.Path]::ChangeExtension($_.FullName, '.png'), [Convert]::FromBase64String([System.IO.File]::ReadAllText($_.FullName))); Remove-Item -LiteralPath $_.FullName }";
  const exportResult=await tools.exec_command({cmd,max_output_tokens:300});if(exportResult.exit_code!==0)throw new Error(exportResult.output);
  text({captured:name,size:meta.size});image(primary);
 }
})
