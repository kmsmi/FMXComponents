unit FMX.ScrollableList;

interface

uses
  System.Classes, System.SysUtils, System.Math, System.Math.Vectors,
  System.Types, System.UITypes, FMX.Types, FMX.Layouts, FMX.Graphics,
  FMX.Controls, FMX.Objects, FMX.Ani, FMX.ComponentsCommon,
  System.Generics.Collections;

type
  [ComponentPlatformsAttribute(TFMXPlatforms)]
  TFMXScrollableList = class(TLayout)
  private
    FContainer: TLayout;
    FItemIndex: Integer;       // <<< LOOP: внутренний индекс (в развёрнутом списке)
    FRealCount: Integer;       // <<< LOOP: число реальных элементов
    FLoop: Boolean;            // <<< LOOP
    FLoopItems: TStringList;   // <<< LOOP: развёрнутый (утроенный) список
    FTextList: TArray<TText>;
    FDownPos: Single;
    FIsDown: Boolean;
    FDownIndex: Integer;
    FAnimation: TFloatAnimation;
    FItems: TStrings;
    FItemHeight: Single;
    FOnChange: TNotifyEvent;
    FFontColor: TAlphaColor;
    FSelectedColor: TAlphaColor;
    FSelectedItemHeight: Single;
    FDownItem: Integer;
    FFontFamily: string;
    FFontSize: Single;
    FSelectedFontSize: Single;
    function GetDisplayItems: TStrings;        // <<< LOOP
    function WrapIndex(const Value: Integer): Integer; // <<< LOOP
    function GetItemIndex: Integer;            // <<< LOOP
    procedure SetItemIndex(const Value: Integer);
    procedure SetInternalIndex(const Value: Integer); // <<< LOOP
    procedure RebuildItems;                    // <<< LOOP
    procedure SetLoop(const Value: Boolean);   // <<< LOOP
    procedure ItemsChanged(Sender: TObject);   // <<< LOOP
     procedure LayoutTexts; // <<< LOOP
    procedure AdjustTexts;
    procedure CreateTexts;
    procedure SetItems(const Value: TStrings);
    procedure SetItemHeight(const Value: Single);
    procedure SetOnChange(const Value: TNotifyEvent);
    procedure SetSelectedColor(const Value: TAlphaColor);
    procedure SetSelectedItemHeight(const Value: Single);
    procedure SetFontFamily(const Value: string);
    procedure SetFontSize(const Value: Single);
    procedure SetSelectedFontSize(Value: Single);
    procedure SetFontColor(Value: TAlphaColor);
  protected
    procedure Resize; override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Single); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure Loaded; override;
    destructor Destroy; override;
    procedure SetData(const AList: TArray<string>); reintroduce;
    function GetSelected: string;
  published
    property FontFamily: string read FFontFamily write SetFontFamily;
    property FontSize: Single read FFontSize write SetFontSize;
    property SelectedFontSize: Single read FSelectedFontSize write SetSelectedFontSize;
    property SelectedColor: TAlphaColor read FSelectedColor write SetSelectedColor;
    property FontColor: TAlphaColor read FFontColor write SetFontColor;
    property ItemHeight: Single read FItemHeight write SetItemHeight;
    property SelectedItemHeight: Single read FSelectedItemHeight write SetSelectedItemHeight;
    property Items: TStrings read FItems write SetItems;
    property Loop: Boolean read FLoop write SetLoop; // <<< LOOP
    property ItemIndex: Integer read GetItemIndex write SetItemIndex; // <<< LOOP
    property OnChange: TNotifyEvent read FOnChange write SetOnChange;
  end;

implementation



function TFMXScrollableList.WrapIndex(const Value: Integer): Integer;
begin
  if FRealCount > 0 then
    Result := ((Value mod FRealCount) + FRealCount) mod FRealCount
  else
    Result := Value;
end;

function TFMXScrollableList.GetDisplayItems: TStrings;
begin
  if FLoop and (FRealCount > 0) then
    Result := FLoopItems
  else
    Result := FItems;
end;

procedure TFMXScrollableList.RebuildItems;
var
  C: Integer;
begin
  if (FItems = nil) or (FLoopItems = nil) then // <<< LOOP
    Exit;

  FRealCount := FItems.Count;
  FLoopItems.Clear;
  if FLoop and (FRealCount > 0) then
    for C := 1 to 3 do
      FLoopItems.AddStrings(FItems);
end;

function TFMXScrollableList.GetItemIndex: Integer;
begin
  if FItemIndex < 0 then
    Exit(-1); // «нет выбора» остаётся «нет выбора»
  if FLoop and (FRealCount > 0) then
    Result := WrapIndex(FItemIndex)
  else
    Result := FItemIndex;
end;

procedure TFMXScrollableList.SetItemIndex(const Value: Integer);
begin
  if FLoop and (FRealCount > 0) then
  begin
    if Value < 0 then
      SetInternalIndex(FRealCount) // в режиме Loop «сброс» = первый элемент
    else
      SetInternalIndex(WrapIndex(Value) + FRealCount)
  end
  else
    SetInternalIndex(Value);
end;

procedure TFMXScrollableList.SetInternalIndex(const Value: Integer);
begin
  if not Assigned(FContainer) then // <<< LOOP
  begin
    FItemIndex := Value; // запоминаем, отрисуется позже в Loaded
    Exit;
  end;

  if FItemIndex <> Value then
  begin
    FItemIndex := Value;
    LayoutTexts;
//    CreateTexts;
//    AdjustTexts;
    FContainer.Position.Y := -(FItemIndex - 1) * ItemHeight;
  end;
end;

procedure TFMXScrollableList.SetLoop(const Value: Boolean);
begin
  if FLoop <> Value then
  begin
    FLoop := Value;
    RebuildItems;
    if FRealCount > 0 then
    begin
      if FLoop then
      begin
        if FItemIndex < 0 then
          SetInternalIndex(FRealCount)
        else
          SetInternalIndex(WrapIndex(FItemIndex) + FRealCount);
      end
      else
        SetInternalIndex(WrapIndex(FItemIndex));
    end;
    if FRealCount = 0 then
    begin
      CreateTexts;
      AdjustTexts;
    end;
  end;
end;

procedure TFMXScrollableList.ItemsChanged(Sender: TObject);
var
  SavedReal: Integer;
begin
  // запоминаем выбранный элемент как реальный индекс
  SavedReal := -1;
  if (FItemIndex >= 0) and (FRealCount > 0) then
    SavedReal := WrapIndex(FItemIndex);

  RebuildItems;

  if FRealCount = 0 then
  begin
    FItemIndex := -1;
    if Assigned(FContainer) then
    begin
      CreateTexts;
      AdjustTexts;
      FContainer.Position.Y := ItemHeight; // пустой список — окно в нейтральном виде
    end;
    Exit;
  end;

  if SavedReal >= FRealCount then
    SavedReal := FRealCount - 1; // список укоротился — зажимаем выбор

  FItemIndex := -2; // <<< LOOP: форсируем пересборку, см. ниже

  if FLoop then
  begin
    if SavedReal >= 0 then
      SetInternalIndex(SavedReal + FRealCount)
    else
      SetInternalIndex(FRealCount); // выбора не было — первый элемент
  end
  else
  begin
    if SavedReal < 0 then
      SavedReal := 0;
    SetInternalIndex(SavedReal); // сохраняем выбор в обычном режиме тоже
  end;
end;

{ TFMXScrollableList }

procedure TFMXScrollableList.AdjustTexts;
var
  I: Integer;
begin
  for I := 0 to High(FTextList) do
  begin
    FTextList[I].TextSettings.Font.Family := FFontFamily;
    if I = FItemIndex then
    begin
      FTextList[I].Height := SelectedItemHeight;
      FTextList[I].TextSettings.Font.Size := FSelectedFontSize;
      FTextList[I].TextSettings.FontColor := FSelectedColor;
    end
    else
    begin
      FTextList[I].Height := ItemHeight;
      FTextList[I].TextSettings.FontColor := FFontColor;
      FTextList[I].TextSettings.Font.Size := FFontSize;
    end;
  end;
end;

procedure TFMXScrollableList.LayoutTexts;
var
  I: Integer;
  Y: Single;
  AItems: TStrings;
begin
  AItems := GetDisplayItems;
  if (Length(FTextList) <> AItems.Count) then
  begin
    CreateTexts;
    Exit;
  end;
  Y := 0;
  for I := 0 to High(FTextList) do
  begin
    FTextList[I].Text := AItems[I]; // <<< LOOP: содержимое тоже актуализируем
    FTextList[I].Position.Y := Y;
    if I = FItemIndex then
      Y := Y + FSelectedItemHeight
    else
      Y := Y + FItemHeight;
  end;
  FContainer.Height := Y;
  AdjustTexts;
end;

procedure TFMXScrollableList.CreateTexts;
var
  I: Integer;
  t: TText;
  Y: Single;
  AItems: TStrings;
begin
  if FContainer = nil then // <<< LOOP: конструктор ещё не добрался до контейнера
    Exit;

  AItems := GetDisplayItems; // <<< LOOP: работаем с развёрнутым списком

  for I := High(FTextList) downto 0 do
    FTextList[I].Free;

  FContainer.Height := (FItemHeight * AItems.Count - 1) + FSelectedItemHeight;

  SetLength(FTextList, AItems.Count);
  Y := 0;
  for I := 0 to AItems.Count - 1 do
  begin
    t := TText.Create(Self);
    t.Stored := False;
    t.Text := AItems[I];
    t.Position.X := 0;
    t.Position.Y := Y;
    // <<< LOOP: было сравнение с ItemIndex (свойством) — в режиме Loop оно
    // сравнивало бы внутренний индекс с зацикленным; сравниваем с внутренним
    if I = FItemIndex then
      t.Height := SelectedItemHeight
    else
      t.Height := ItemHeight;
    t.Width := Width;
    t.HitTest := False;
    t.Parent := FContainer;

    FTextList[I] := t;
    Y := Y + t.Height;
  end;
  AdjustTexts;
end;

constructor TFMXScrollableList.Create(AOwner: TComponent);
begin
  inherited;
  FItemHeight := 52;
  FSelectedItemHeight := 59;
  Width := 64;
  Height := FItemHeight * 3;
  FItems := TStringList.Create;
  FLoopItems := TStringList.Create; // <<< LOOP
  FRealCount := FItems.Count;       // <<< LOOP
  TStringList(FItems).OnChange := ItemsChanged; // <<< LOOP
  FItems.AddStrings(['1', '2', '3', '4', '5', '6', '7']);
  FLoop := False;                   // <<< LOOP
  FFontFamily := 'Segoe UI';
  FFontSize := 18;
  FSelectedFontSize := 24;
  FFontColor := TAlphaColors.Black;
  FSelectedColor := $FF1EB9C1;
  FIsDown := False;
  FItemIndex := 0;
  HitTest := True;
  ClipChildren := True;
  AutoCapture := True;

  FContainer := TLayout.Create(Self);
  FContainer.Position.X := 0;
  FContainer.Position.Y := ItemHeight;
  FContainer.Width := Width;
  FContainer.Height := FItemHeight * FItems.Count;
  FContainer.Stored := False;
  FContainer.Parent := Self;
  FAnimation := TFloatAnimation.Create(Self);
  FAnimation.PropertyName := 'Position.Y';
  FAnimation.Parent := FContainer;
  FAnimation.Duration := 0.2;
end;

destructor TFMXScrollableList.Destroy;
begin
  FItems.Free;
  FLoopItems.Free; // <<< LOOP
  inherited;
end;

function TFMXScrollableList.GetSelected: string;
begin
  // <<< LOOP: защита от индекса -1 (после SetItems до первого выбора)
  if (ItemIndex < 0) or (ItemIndex >= FItems.Count) then
    Exit('');
  Result := FItems[ItemIndex];
end;

procedure TFMXScrollableList.Loaded;
begin
  inherited;
  CreateTexts;
end;

procedure TFMXScrollableList.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
begin
  inherited;
  FDownPos := Y;
  FDownIndex := FItemIndex; // внутренний индекс
  FIsDown := True;
  FDownItem := ItemIndex;   // внешний (зацикленный) — для сравнения в OnChange
end;

procedure TFMXScrollableList.MouseMove(Shift: TShiftState; X, Y: Single);
var
  Delta, NewY: Single;
  NewIndex: Integer;
begin
  inherited;
  if not FIsDown then
    Exit;

  Delta := Y - FDownPos;
  NewY := (1 - FDownIndex) * FItemHeight + Delta;
  NewY := Max(Min(FItemHeight, NewY), (2 - GetDisplayItems.Count) * FItemHeight);
  NewIndex := Round(-NewY / FItemHeight) + 1;

  // <<< LOOP: переякоривание. Держим внутренний индекс в средней копии
  // [FRealCount .. 2*FRealCount-1], при выходе сдвигаем всё на длину одной копии.
  // Копии идентичны, поэтому сдвиг визуально незаметен.

  if FLoop and (FRealCount > 0) then
  begin
    while NewIndex < FRealCount do
    begin
      FDownIndex := FDownIndex + FRealCount;
      NewY := NewY - FRealCount * FItemHeight; // было +, должно быть -
      NewIndex := NewIndex + FRealCount;
    end;
    while NewIndex >= 2 * FRealCount do
    begin
      FDownIndex := FDownIndex - FRealCount;
      NewY := NewY + FRealCount * FItemHeight; // было -, должно быть +
      NewIndex := NewIndex - FRealCount;
    end;
  end;

  SetInternalIndex(NewIndex);

  FContainer.Position.Y := NewY;

  if ItemIndex <> FDownItem then
    if Assigned(FOnChange) then
      FOnChange(Self);
end;

procedure TFMXScrollableList.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Single);
var
  AdjustY: Single;
begin
  inherited;
  if FIsDown then
  begin
    FIsDown := False;
    // <<< LOOP: было (1 - ItemIndex) — в режиме Loop считаем от внутреннего индекса
    AdjustY := (1 - FItemIndex) * FItemHeight;
    FAnimation.StartValue := FContainer.Position.Y;
    FAnimation.StopValue := AdjustY;
    FAnimation.Start;

    if ItemIndex <> FDownItem then
      if Assigned(FOnChange) then
        FOnChange(Self);
  end;
end;

procedure TFMXScrollableList.Resize;
var
  I: Integer;
begin
  inherited;
  Height := FItemHeight * 3;
  if Assigned(FContainer) then
    FContainer.Width := Width;
  for I := 0 to High(FTextList) do
    FTextList[I].Width := Width;
end;

procedure TFMXScrollableList.SetItemHeight(const Value: Single);
begin
  if FItemHeight <> Value then
  begin
    FItemHeight := Value;
    Height := 3 * FItemHeight;
  end;
end;

procedure TFMXScrollableList.SetItems(const Value: TStrings);
begin
  FItems.Assign(Value);
  ItemsChanged(nil); // <<< LOOP
end;

procedure TFMXScrollableList.SetOnChange(const Value: TNotifyEvent);
begin
  FOnChange := Value;
end;

procedure TFMXScrollableList.SetSelectedColor(const Value: TAlphaColor);
begin
  if FSelectedColor <> Value then
  begin
    FSelectedColor := Value;
    AdjustTexts;
  end;
end;

procedure TFMXScrollableList.SetSelectedFontSize(Value: Single);
begin
  if FSelectedFontSize <> Value then
  begin
    FSelectedFontSize := Value;
    AdjustTexts;
  end;
end;

procedure TFMXScrollableList.SetSelectedItemHeight(const Value: Single);
begin
  FSelectedItemHeight := Value;
end;

procedure TFMXScrollableList.SetData(const AList: TArray<string>);
begin
  FItems.Clear;
  FItems.AddStrings(AList);
  ItemsChanged(nil); // <<< LOOP
end;

procedure TFMXScrollableList.SetFontColor(Value: TAlphaColor);
begin
  if FFontColor <> Value then
  begin
    FFontColor := Value;
    AdjustTexts;
  end;
end;

procedure TFMXScrollableList.SetFontFamily(const Value: string);
begin
  if FFontFamily <> Value then
  begin
    FFontFamily := Value;
    AdjustTexts;
  end;
end;

procedure TFMXScrollableList.SetFontSize(const Value: Single);
begin
  if FFontSize <> Value then
  begin
    FFontSize := Value;
    AdjustTexts;
  end;
end;

end.

