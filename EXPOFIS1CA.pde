// === Tráfico en recta (m) – fullscreen, editor con sliders/paleta, pausa y reinicio de simulación ===
// 6 carros. La simulación se detiene cuando el PRIMERO llega al final.
// Distancias (gap) = POSICIÓN INICIAL. Slider de gap previsualiza al arrastrar.

final int N = 6;
float pxPorMetro = 4.0;
float Lm = 300;
float dt = 1.0/60f;

boolean corriendo = false, terminada = false;

float yPista;
Road road;
ArrayList<Car> cars = new ArrayList<Car>();

// Márgenes de la pista (px)
final float LEFT_MARGIN = 60;
final float RIGHT_MARGIN = 60;

// ---------- Layout (UI superior) ----------
float COL_W   = 360;
float GAP_X   = 60;
float LEFT_X, LEFT_Y;
float MID_X,  MID_Y;

// ---------- UI superior ----------
Dropdown ddCar;
Slider sLong;                       // longitud de pista
Slider sGap, sV0, sA, sTau;         // editor (solo en modo edición)
Button btnSimular, btnPausa, btnResetSim;

// ---------- UI del editor (debajo de sliders) ----------
ColorPalette paleta;
Button btnGuardar, btnRestablecer;

// ---------- Estado del editor ----------
boolean showEditor = false;         // ¿mostrar sliders/paleta?
int editIndex = -1;                 // carro que se edita (-1 = ninguno)
float bufGap, bufV0, bufA, bufTau;  // buffers
int   bufCol;
float snapGap, snapV0, snapA, snapTau; // snapshot para Restablecer
int   snapCol;

PFont f14, f12;

// =================== Sketch ===================
void settings(){ fullScreen(); smooth(8); }

void setup(){
  f14 = createFont("Arial", 16);
  f12 = createFont("Arial", 12);
  textFont(f14);

  // Layout
  COL_W = max(320, width*0.22);
  GAP_X = max(48,  width*0.04);
  LEFT_X = 40;          LEFT_Y = 60;

  // ► Empujar sección del dropdown más a la derecha (ajusta este SHIFT si quieres)
  float MID_SHIFT = max(120, width*0.12);
  MID_X  = LEFT_X + COL_W + GAP_X + MID_SHIFT;  
  MID_Y  = 60;

  yPista = height*0.72f;
  road   = new Road(Lm, yPista);

  // Longitud máxima de pista según pantalla y márgenes
  float LmMax = (width - LEFT_MARGIN - RIGHT_MARGIN) / pxPorMetro;

  // LEFT: pista y simulación
  sLong      = new Slider(LEFT_X, LEFT_Y+30, COL_W, 14, 100, LmMax, Lm, "Longitud (m)", 0, "m");
  btnSimular = new Button(LEFT_X, LEFT_Y+90,                  COL_W, 48, "Simular",       color(30,160,80));
  btnPausa   = new Button(LEFT_X, LEFT_Y+90+48+14,            COL_W, 40, "Pausar",        color(220));
  btnResetSim= new Button(LEFT_X, btnPausa.y+btnPausa.h+12,   COL_W, 40, "Reiniciar sim", color(210));

  // MID: selección de carro
  ddCar = new Dropdown(MID_X, MID_Y, 240, 36,
           new String[]{"carro #1","carro #2","carro #3","carro #4","carro #5","carro #6"});

  // Sliders del editor (aparecen sólo si showEditor = true)
  sGap = new Slider(MID_X, MID_Y+70,   COL_W, 14, 0, 50, 6,   "distancia (m)",       0, "m");
  sV0  = new Slider(MID_X, MID_Y+130,  COL_W, 14, 0, 60, 12,  "v. inicial (m/s)",    1, "m/s");
  sA   = new Slider(MID_X, MID_Y+190,  COL_W, 14, 0, 8,  2,   "aceleración (m/s²)",  1, "m/s²");
  sTau = new Slider(MID_X, MID_Y+250,  COL_W, 14, 0, 3.0,1.0, "tiempo reacción (s)", 1, "s");

  // Paleta justo DEBAJO de los sliders + botones
  float palY = MID_Y + 310;
  paleta = new ColorPalette(MID_X, palY, 10);
  btnGuardar      = new Button(MID_X, palY + paleta.size + 16, 160, 40, "Guardar",      color(40,160,90));
  btnRestablecer  = new Button(MID_X + 180, palY + paleta.size + 16, 160, 40, "Restablecer",  color(210));

  construirPorDefecto();
  showEditor = false;  editIndex = -1;
}

void draw(){
  background(248);

  // Actualiza longitud si movieron slider
  if(abs(Lm - sLong.value) > 1e-3){
    Lm = sLong.value;
    road = new Road(Lm, yPista);
    recomputePositionsFromGaps();
  }

  // Simulación
  if(corriendo && !terminada){
    for(int i=0;i<N;i++){
      Car me = cars.get(i);
      Car leader = (i==N-1)? null : cars.get(i+1);
      me.update(leader);
    }
    if(cars.get(N-1).fin){ corriendo=false; terminada=true; }
  }

  // Pista y carros
  road.draw();
  for(int i=0;i<N;i++){
    Car c = cars.get(i);
    c.draw();
    drawSpeedLabel(c, i);
  }

  // Títulos
  fill(30); noStroke(); textFont(f14);
  text("Pista (metros)", LEFT_X, LEFT_Y-10);
  text("Config. por carro", MID_X, MID_Y-10);

  // UI superior
  sLong.draw();
  btnPausa.label = corriendo ? "Pausar" : "Reanudar";
  btnSimular.draw(!corriendo && !terminada);
  btnPausa.draw(true);
  btnResetSim.draw(true);
  ddCar.draw();  // se bloquea por interacción cuando showEditor==true (ver mousePressed)

  // Editor condicional
  if(showEditor){
    sGap.draw();  sV0.draw();  sA.draw();  sTau.draw();
    paleta.setPos(MID_X, sTau.y + 60);
    paleta.draw();
    btnGuardar.setPos(MID_X, paleta.y + paleta.size + 16);
    btnRestablecer.setPos(MID_X + 180, paleta.y + paleta.size + 16);
    btnGuardar.draw(true);
    btnRestablecer.draw(true);
  }

  // Estado
  fill(40); textFont(f14);
  String est = terminada ? "terminado" : (corriendo ? "simulando" : "listo");
  text("Escala: " + pxPorMetro + " px/m    dt=" + nf(dt,1,3) + "    (6 carros, sin lazo)    Estado: " + est,
       LEFT_X, btnResetSim.y + btnResetSim.h + 28);
}

// =================== Interacción ===================
void mousePressed(){
  // Dropdown: BLOQUEADO mientras edito
  if(!showEditor && ddCar.mousePressed()) return;

  // Sliders y editor
  if(showEditor){
    if(sGap.mousePressed()) return;
    if(sV0.mousePressed())  return;
    if(sA.mousePressed())   return;
    if(sTau.mousePressed()) return;

    Integer pick = paleta.mousePressed();
    if(pick != null){ bufCol = pick; return; }

    if(btnGuardar.hit(mouseX, mouseY)){
      applyBufferToCar(editIndex);
      showEditor=false; editIndex=-1;
      return;
    }
    if(btnRestablecer.hit(mouseX, mouseY)){
      // Revertir a snapshot
      Car c = cars.get(editIndex);
      c.gapAfter = (editIndex < N-1)? snapGap : c.gapAfter;
      c.v0 = snapV0; c.aMax = snapA; c.tau = snapTau; c.col = snapCol;
      recomputePositionsFromGaps();
      showEditor=false; editIndex=-1;
      return;
    }
  }

  // Longitud
  if(sLong.mousePressed()) return;

  // Botones de simulación
  if(btnSimular.hit(mouseX, mouseY) && !corriendo && !terminada){
    corriendo = true; return;
  }
  if(btnPausa.hit(mouseX, mouseY)){
    if(!terminada) corriendo = !corriendo;
    return;
  }
  if(btnResetSim.hit(mouseX, mouseY)){
    resetSimulationOnly();
    return;
  }
}

void mouseDragged(){
  boolean moved = false;

  moved |= sLong.mouseDragged();

  if(showEditor){
    moved |= sGap.mouseDragged();
    moved |= sV0.mouseDragged();
    moved |= sA.mouseDragged();
    moved |= sTau.mouseDragged();

    if(moved){
      // Actualiza buffer
      bufGap = (editIndex < N-1)? sGap.value : 0;
      bufV0  = sV0.value;
      bufA   = sA.value;
      bufTau = sTau.value;

      // PREVISUALIZACIÓN: la distancia inicial se ve al instante
      if(editIndex < N-1){
        cars.get(editIndex).gapAfter = bufGap;
        recomputePositionsFromGaps();
      }
    }
  }
}

void mouseReleased(){
  sLong.mouseReleased();
  if(showEditor){
    sGap.mouseReleased(); sV0.mouseReleased(); sA.mouseReleased(); sTau.mouseReleased();
  }
}

void keyPressed(){
  if(key=='r' || key=='R') resetSimulationOnly();
  if(key=='p' || key=='P'){ if(!terminada) corriendo=!corriendo; }
}

// Selección desde el dropdown
void onCarSelected(int idx){
  editIndex = idx;
  loadBufferFromCar(idx);
  showEditor = true;
}

// =================== Datos / lógica ===================
void construirPorDefecto(){
  cars.clear();
  terminada=false; corriendo=false;

  float len = 4.5;
  float[] gaps = {6,6,6,6,6};   // 5 útiles
  float[] v0  = {12,14,16,18,20,22};
  float[] a0  = {2,2,2,2,2,2};
  float[] tau0= {1,1,1,1,1,1};
  int[]   cols= new int[]{ color(220,80,60), color(60,160,230), color(255,190,70),
                           color(80,200,120), color(200,120,240), color(30,190,170) };

  float s = 0.5*len;
  for(int i=0;i<N;i++){
    Car c = new Car("Carro "+(i+1), s, v0[i], a0[i], tau0[i], cols[i]);
    c.gapAfter = (i<N-1)? gaps[i] : 0;
    cars.add(c);
    if(i<N-1) s += len + c.gapAfter;
  }
  clampInside();
}

void resetSimulationOnly(){
  // No cambia parámetros ni colores ni Lm. Solo reinicia posiciones/velocidades.
  corriendo=false; terminada=false;
  recomputePositionsFromGaps();
  for(Car c: cars){ c.v = c.v0; c.fin=false; }
}

void loadBufferFromCar(int idx){
  Car c = cars.get(idx);
  bufV0 = c.v0; bufA = c.aMax; bufTau = c.tau; bufCol = c.col;
  bufGap = (idx < N-1)? c.gapAfter : 0;

  // snapshot para Restablecer
  snapV0 = c.v0; snapA = c.aMax; snapTau = c.tau; snapCol = c.col;
  snapGap = (idx < N-1)? c.gapAfter : 0;

  // Sincroniza sliders/paleta
  sV0.value  = bufV0;
  sA.value   = bufA;
  sTau.value = bufTau;
  if(idx < N-1){ sGap.value = bufGap; sGap.enabled = true; } else { sGap.value = 0; sGap.enabled=false; }
  paleta.setSelected(bufCol);
}

void applyBufferToCar(int idx){
  Car c = cars.get(idx);
  c.v0   = bufV0;
  c.aMax = bufA;
  c.tau  = bufTau;
  c.col  = bufCol;
  if(idx < N-1) c.gapAfter = bufGap;

  if(!corriendo){
    recomputePositionsFromGaps();
    for(Car k: cars){ k.v = k.v0; }
  }
}

void recomputePositionsFromGaps(){
  float s = 0.5*cars.get(0).lenM;
  for(int i=0;i<N;i++){
    cars.get(i).s = s;
    if(i<N-1) s += cars.get(i).lenM + cars.get(i).gapAfter;
  }
  clampInside();
}

void clampInside(){
  float ultimoFrente = cars.get(N-1).nose();
  if(ultimoFrente > Lm){
    float exceso = ultimoFrente - Lm;
    float sumaGaps = 0;
    for(int i=0;i<N-1;i++) sumaGaps += cars.get(i).gapAfter;
    if(sumaGaps > 1e-6){
      float factor = max(0, (sumaGaps - exceso)/sumaGaps);
      float s = 0.5*cars.get(0).lenM;
      for(int i=0;i<N;i++){
        cars.get(i).s = s;
        if(i<N-1){
          cars.get(i).gapAfter *= factor;
          s += cars.get(i).lenM + cars.get(i).gapAfter;
        }
      }
      if(editIndex >=0 && editIndex < N-1) sGap.value = cars.get(editIndex).gapAfter;
    } else {
      float shift = exceso;
      for(Car c: cars) c.s -= shift;
    }
  }
}

// =================== Modelo ===================
class Road {
  float Lm, x0px, x1px, ypx;
  Road(float Lm, float ypx){
    this.Lm = max(50, Lm);
    this.x0px = LEFT_MARGIN;
    this.x1px = LEFT_MARGIN + this.Lm * pxPorMetro;
    this.ypx  = ypx;
  }
  PVector pos(float s_m){
    float s = constrain(s_m, 0, Lm);
    return new PVector(x0px + s*pxPorMetro, ypx);
  }
  void draw(){
    // Carril
    stroke(50); strokeWeight(10);
    line(x0px, ypx, x0px + Lm*pxPorMetro, ypx);

    // Ticks y etiquetas cada 50 m
    pushStyle();
    int step = 50;
    stroke(70); strokeWeight(2);
    for(int s=0; s<=Lm; s+=step){
      float x = x0px + s*pxPorMetro;
      line(x, ypx-8, x, ypx+8);
    }
    fill(60); noStroke(); textFont(f12); textAlign(CENTER, TOP);
    for(int s=0; s<=Lm; s+=step){
      float x = x0px + s*pxPorMetro;
      text(s + " m", x, ypx+12);
    }
    popStyle();
  }
}

class Car {
  String name;
  float s, v, v0;
  float aMax, tau;
  float lenM = 4.5;
  float vMax = 40, bMax = 6;
  float gapAfter; // distancia libre al siguiente (para colocación)
  int col;
  boolean fin=false;

  Car(String name, float s0, float v0, float aMax, float tau, int col){
    this.name=name; this.s=s0; this.v0=v0; this.v=v0; this.aMax=aMax; this.tau=tau; this.col=col;
  }
  float nose(){ return s + 0.5*lenM; }
  float tail(){ return s - 0.5*lenM; }

  void update(Car leader){
    if(fin) return;

    float s0safe = 1.5;
    float leaderTail = (leader==null)? road.Lm : leader.tail();
    float leaderV    = (leader==null)? 0       : leader.v;
    float gap = leaderTail - this.nose();
    float desired = s0safe + v * tau;

    if(gap < desired) v -= bMax*dt; else v += aMax*dt;
    v = constrain(v, 0, vMax);
    s += v*dt;

    if(s < 0.5*lenM){ s = 0.5*lenM; v = 0; }
    if(nose() >= road.Lm){ s  = road.Lm - 0.5*lenM; v = 0; fin = true; }

    if(leader!=null){
      float minGap = 1.0;
      float targetFront = leader.tail() - minGap;
      if(this.nose() > targetFront){
        s = targetFront - 0.5*lenM;
        v = min(v, leaderV);
      }
    }
  }

  void draw(){
    pushStyle();
    PVector p = road.pos(s);
    float lenPx = lenM*pxPorMetro, widPx = 14;
    stroke(25); strokeWeight(1.4);
    fill(col);
    rectMode(CENTER);
    rect(p.x, p.y, lenPx, widPx, 4);
    popStyle();
  }
}

// =================== Etiquetas de velocidad ===================
void drawSpeedLabel(Car c, int idx){
  pushStyle();
  PVector p = road.pos(c.s);
  String t = nf(c.v,1,1) + " m/s";
  float w = textWidth(t) + 14, h = 22;
  float yOffset = (idx % 2 == 0) ? 24 : 44;
  float y = p.y - yOffset;

  stroke(c.col); strokeWeight(2);
  fill(255);
  rectMode(CENTER);
  rect(p.x, y, w, h, 6);
  fill(20); noStroke();
  textAlign(CENTER, CENTER);
  text(t, p.x, y);
  popStyle();
}

// =================== Widgets ===================
class Button {
  float x,y,w,h; String label; int fillCol;
  Button(float x,float y,float w,float h,String label,int fillCol){
    this.x=x; this.y=y; this.w=w; this.h=h; this.label=label; this.fillCol=fillCol;
  }
  void setPos(float nx,float ny){ x=nx; y=ny; }
  void draw(boolean enabled){
    pushStyle();
    noStroke(); fill(0,0,0,40); rectMode(CORNER);
    rect(x+2, y+3, w, h, 10);
    stroke(60); strokeWeight(1.5);
    fill(enabled? fillCol : lerpColor(fillCol, color(200), 0.5));
    rect(x, y, w, h, 10);
    fill(20);
    float tw = textWidth(label);
    float th = textAscent() + textDescent();
    float tx = x + (w - tw)/2.0;
    float ty = y + (h - th)/2.0 + textAscent();
    textAlign(LEFT, BASELINE);
    text(label, tx, ty);
    popStyle();
  }
  boolean hit(float mx,float my){ return mx>=x && mx<=x+w && my>=y && my<=y+h; }
}

class Slider {
  float x,y,w,h;
  float minV,maxV,value;
  String label;
  boolean dragging=false;
  boolean enabled=true;
  int decimals;
  String unit;

  Slider(float x,float y,float w,float h,float minV,float maxV,float value,String label,int decimals,String unit){
    this.x=x; this.y=y; this.w=w; this.h=h;
    this.minV=minV; this.maxV=maxV; this.value=value; this.label=label;
    this.decimals=decimals; this.unit = unit==null? "" : unit;
  }
  void draw(){
    pushStyle();
    fill(40); noStroke(); text(label, x, y-10);

    // pista
    stroke(170); strokeWeight(4); line(x, y+h/2, x+w, y+h/2);

    // knob
    float t = map(value, minV, maxV, 0, 1);
    float kx = x + t*w;
    noStroke(); fill(enabled? color(80,160,230): color(170));
    circle(kx, y+h/2, h*1.6);

    // ¿mouse encima de la banda?
    boolean over = (mouseX >= x-8 && mouseX <= x+w+8 && abs(mouseY - (y+h/2)) <= 18);

    // burbuja de valor
    String vs = nf(value, 1, decimals) + (unit.equals("")? "" : " " + unit);
    float pad = over ? 8 : 5;
    float bubH = over ? 24 : 14;
    textFont(over ? f14 : f12);
    float tw = textWidth(vs) + 2*pad;
    stroke(180); fill(255);
    rectMode(CENTER); rect(kx, y - (over?22:16), tw, bubH, 6);
    fill(20); noStroke();
    textAlign(CENTER, CENTER); text(vs, kx, y - (over?22:16));
    textAlign(LEFT, BASELINE);
    textFont(f14); // restaurar

    // ticks 0 / max
    fill(70); textFont(f12);
    text(nf(minV,1,(maxV-minV<=10)?1:0), x, y+h+12);
    String maxS = nf(maxV,1,(maxV-minV<=10)?1:0);
    text(maxS, x+w-textWidth(maxS), y+h+12);
    popStyle();
  }
  boolean mousePressed(){
    if(!enabled) return false;
    if(mouseX>=x && mouseX<=x+w && mouseY>=y && mouseY<=y+h+10){ dragging=true; setByMouse(); return true; }
    return false;
  }
  boolean mouseDragged(){ if(dragging){ setByMouse(); return true; } return false; }
  void mouseReleased(){ dragging=false; }
  void setByMouse(){ float t = constrain((mouseX - x)/w, 0, 1); value = lerp(minV, maxV, t); }
}

class Dropdown {
  float x, y, w, h;
  String[] items;
  int selectedIndex;
  boolean isOpen;

  Dropdown(float x, float y, float w, float h, String[] items){
    this.x=x; this.y=y; this.w=w; this.h=h;
    this.items=items; this.selectedIndex=0; this.isOpen=false;
  }
  void draw(){
    pushStyle();
    // fondo suave
    noStroke(); fill(255,230); rect(x-6, y-6, w+12, h+12, 10);
    // caja
    stroke(60); strokeWeight(1.5); fill(255); rect(x, y, w, h, 10);

    // texto CENTRADO dentro de caja dejando margen para flecha
    float arrowPad = 26;
    float cx = x + (w - arrowPad)/2.0;
    String lbl = (editIndex==-1) ? "selecciona un carro" : items[selectedIndex];
    fill(30); noStroke(); textAlign(CENTER, CENTER);
    text(lbl, cx, y + h/2);

    // flecha
    noStroke(); fill(80);
    float ay = y + h/2;
    triangle(x+w-18, ay-4, x+w-6, ay-4, x+w-12, ay+4);

    // lista
    if(isOpen){
      float iy = y + h + 2;
      for(int i=0;i<items.length;i++){
        stroke(220); fill(255); rect(x, iy, w, h, 10);
        fill(30); noStroke(); textAlign(LEFT, CENTER);
        text(items[i], x+10, iy+h/2);
        iy += h + 2;
      }
    }
    popStyle();
  }
  boolean mousePressed(){
    if(hit(x,y,w,h)){ isOpen=!isOpen; return true; }
    if(isOpen){
      float iy = y + h + 2;
      for(int i=0;i<items.length;i++){
        if(hit(x,iy,w,h)){ selectedIndex=i; isOpen=false; onCarSelected(i); return true; }
        iy += h + 2;
      }
      isOpen=false;
    }
    return false;
  }
  boolean hit(float X,float Y,float W,float H){ return mouseX>=X && mouseX<=X+W && mouseY>=Y && mouseY<=Y+H; }
}

class ColorPalette {
  float x,y; float size=28; float gap=10; int[] cols; int selected=-1;
  ColorPalette(float x,float y,int rows){
    this.x=x; this.y=y;
    cols = new int[]{ color(220,80,60), color(60,160,230), color(80,200,120), color(255,190,70),
                      color(200,120,240), color(240,120,120), color(120,120,120), color(30,190,170),
                      color(255,140,0), color(60,60,60) };
  }
  void setPos(float nx,float ny){ x=nx; y=ny; }
  float totalWidth(){ return cols.length*size + (cols.length-1)*gap; }
  void draw(){
    pushStyle();
    rectMode(CORNER);
    for(int i=0;i<cols.length;i++){
      float xx = x + i*(size+gap);
      // base blanca
      noStroke(); fill(255); rect(xx-2, y-2, size+4, size+4, 8);
      // color
      stroke(30); fill(cols[i]); rect(xx, y, size, size, 8);
      // marco de selección alineado
      if(selected==i){
        noFill(); stroke(0); strokeWeight(3);
        rect(xx-2, y-2, size+4, size+4, 8);
      }
    }
    popStyle();
  }
  Integer mousePressed(){
    for(int i=0;i<cols.length;i++){
      float xx = x + i*(size+gap);
      if(mouseX>=xx && mouseX<=xx+size && mouseY>=y && mouseY<=y+size){ selected=i; return cols[i]; }
    }
    return null;
  }
  void setSelected(int col){ selected=-1; for(int i=0;i<cols.length;i++) if(cols[i]==col) selected=i; }
}
