const fs = require('fs');
const path = require('path');
const root = path.resolve(__dirname, '..');
const templatePath = path.join(root, 'maps/Bac_Tower_original.json');
if (!fs.existsSync(templatePath)) fs.copyFileSync(path.join(root, 'maps/Bac_NE_Tower.model.json'), templatePath);
const template = JSON.parse(fs.readFileSync(templatePath, 'utf8'));
const rgb = a => a.map(v => v / 255);
const variants = [
  {name:'Bac_SW_Tower', x:501, z:-315.3, scale:0.86, wall:[186,143,108], band:[235,218,191], glass:[65,79,83], fins:3, thickness:2.3},
  {name:'Bac_NW_Tower', x:501, z:-395.9, scale:1.14, wall:[65,78,90], band:[96,115,126], glass:[52,91,106], fins:8, thickness:0.65},
  {name:'Bac_NE_Tower', x:596, z:-395.9, scale:1, wall:[207,211,196], band:[230,233,220], glass:[66,100,91], fins:5, thickness:1.45},
];
for (const v of variants) {
  const model = structuredClone(template);
  delete model.Name;
  const core = model.Children.find(p => p.Name.endsWith('_WindowCore')).Properties;
  const baseY = core.CFrame[1] - core.Size[1] / 2;
  for (const part of model.Children) {
    part.Name = part.Name.replace('Bac_NE_Tower', v.name);
    const p = part.Properties;
    p.CFrame[0] += v.x - 596;
    p.CFrame[2] += v.z + 395.9;
    if (/_(WindowCore|Gable|Band_|Pier_)/.test(part.Name)) {
      p.CFrame[1] = baseY + (p.CFrame[1] - baseY) * v.scale;
      p.Size[1] *= v.scale;
      p.Color = rgb(part.Name.includes('WindowCore') ? v.glass : part.Name.includes('Band_') ? v.band : v.wall);
      if (part.Name.includes('Band_')) p.Size[1] = v.thickness;
    }
  }
  const updatedCore = model.Children.find(p => p.Name.endsWith('_WindowCore')).Properties;
  for (let i=1; i<=v.fins; i++) {
    const p = structuredClone(model.Children.find(p => p.Name.endsWith('_Pier_0')));
    p.Name = `${v.name}_FacadePier_${i}`;
    p.Properties.CFrame[2] = v.z - 24.95 + i * 49.9 / (v.fins + 1);
    p.Properties.Size[2] = v.name === 'Bac_NW_Tower' ? 1.5 : 0.85;
    p.Properties.Color = rgb(v.wall);
    model.Children.push(p);
  }
  const cap = structuredClone(model.Children.find(p => p.Name.endsWith('_Band_14')));
  cap.Name = `${v.name}_RoofCoping`;
  cap.Properties.CFrame[1] = updatedCore.CFrame[1] + updatedCore.Size[1]/2 + 0.3;
  cap.Properties.Size[1] = 0.6;
  model.Children.push(cap);
  fs.writeFileSync(path.join(root, `maps/${v.name}.model.json`), JSON.stringify(model, null, 2)+'\n');
  console.log(v.name, model.Children.length, 'parts');
}
