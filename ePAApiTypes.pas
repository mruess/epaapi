unit ePAApiTypes;

interface

uses
  System.SysUtils, System.Classes, System.JSON;

type
  TDocumentUploadMetadata = record
    Filename: string;
    OriginalFilename: string;
    Title: string;
    TypeCode: string;          // siehe TypeCode-Enum in der Spec
    CreationTime: string;      // ISO 8601
    MimeType: string;
    PracticeSpecialityCode: string;
    ClassCode: string;
    FormatCode: string;
    LanguageCode: string;
    function ToJSON: TJSONObject;
  end;

  TUploadDocumentsRequestApi = record
    Documents: TArray<TDocumentUploadMetadata>;
    AuthorFirstName: string;
    AuthorLastName: string;
    function ToJSON: TJSONObject;
  end;

  TCreatePatientAuthorizationApiRequest = record
    AuditEvidence: string;   // base64-kodiert
    Hcv: string;             // base64-kodiert
    function ToJSON: TJSONObject;
  end;

  TDocument = record
    Id: string;
    Content: string;
    ContentType: string;  // PDF | IMAGE_JPEG | IMAGE_PNG | IMAGE_TIFF | TEXT_PLAIN | TEXT_RICH | MIO | UNSUPPORTED | TEXT_HTML
    MimeType: string;
    class function FromJSON(AJson: TJSONObject): TDocument; static;
  end;

  TDocumentMetaAuthor = record
    Lanr: string;
    FirstName: string;
    LastName: string;
    MiddleName: string;
    class function FromJSON(AJson: TJSONObject): TDocumentMetaAuthor; static;
  end;

  TDocumentMeta = record
    Id: string;
    Name: string;
    CreationTime: string;
    Category: string;  // REPORTS | EMP | NFD | EAB | DENTAL_RECORD | ...
    Author: TDocumentMetaAuthor;
    MimeType: string;
    class function FromJSON(AJson: TJSONObject): TDocumentMeta; static;
    class function ArrayFromJSON(AArray: TJSONArray): TArray<TDocumentMeta>; static;
  end;

  TGetPatientAuthorizationStateResponse = record
    AuthorizationState: string;  // SMCB_CARD_NEEDED | SMCB_PIN_NEEDED | PATIENT_FILING_SYSTEM_NOT_FOUND | AUTHORIZED | EGK_CARD_NEEDED | EGK_CONSENT_NEEDED
    class function FromJSON(AJson: TJSONObject): TGetPatientAuthorizationStateResponse; static;
  end;

  TMedicationIngredient = record
    Name: string;
    StrengthValue: Double;
    StrengthUnit: string;
    DenominatorValue: Double;
    DenominatorUnit: string;
    class function FromJSON(AJson: TJSONObject): TMedicationIngredient; static;
    class function ArrayFromJSON(AArray: TJSONArray): TArray<TMedicationIngredient>; static;
  end;

  // Flache Darstellung des discriminated union MedicationListItem
  // TypeStr = 'PZN' | 'FREE_TEXT' | 'COMPOUND'
  TMedicationListItem = record
    TypeStr: string;
    // PZN-Felder
    Pzn: string;
    Name: string;
    FormCode: string;
    NormSize: string;
    PackagingSize: string;
    PackagingUnit: string;
    // FREE_TEXT-Felder
    Text: string;
    // COMPOUND-Felder
    TotalQuantity: string;
    TotalUnit: string;
    FormText: string;
    // Alle Typen
    Ingredients: TArray<TMedicationIngredient>;
    class function FromJSON(AJson: TJSONObject): TMedicationListItem; static;
  end;

  TPrescriber = record
    Name: string;
    Lanr: string;
    OrganizationName: string;
    OrganizationBsnr: string;
    class function FromJSON(AJson: TJSONObject): TPrescriber; static;
  end;

  TMedicationListEntry = record
    PrescriptionId: string;
    PrescribedOn: string;
    Prescriber: TPrescriber;
    DosageInstruction: string;
    Item: TMedicationListItem;
    class function FromJSON(AJson: TJSONObject): TMedicationListEntry; static;
    class function ArrayFromJSON(AArray: TJSONArray): TArray<TMedicationListEntry>; static;
  end;

implementation

function JStr(AJson: TJSONObject; const AKey: string): string;
var
  V: TJSONValue;
begin
  V := AJson.GetValue(AKey);
  if Assigned(V) then
    Result := V.Value
  else
    Result := '';
end;

function JDbl(AJson: TJSONObject; const AKey: string): Double;
var
  V: TJSONValue;
begin
  V := AJson.GetValue(AKey);
  if Assigned(V) and (V is TJSONNumber) then
    Result := TJSONNumber(V).AsDouble
  else
    Result := 0.0;
end;

{ TDocumentUploadMetadata }

function TDocumentUploadMetadata.ToJSON: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('filename', Filename);
  Result.AddPair('originalFilename', OriginalFilename);
  Result.AddPair('title', Title);
  Result.AddPair('typeCode', TypeCode);
  if CreationTime <> '' then
    Result.AddPair('creationTime', CreationTime);
  if MimeType <> '' then
    Result.AddPair('mimeType', MimeType);
  if PracticeSpecialityCode <> '' then
    Result.AddPair('practiceSpecialityCode', PracticeSpecialityCode);
  if ClassCode <> '' then
    Result.AddPair('classCode', ClassCode);
  if FormatCode <> '' then
    Result.AddPair('formatCode', FormatCode);
  if LanguageCode <> '' then
    Result.AddPair('languageCode', LanguageCode);
end;

{ TUploadDocumentsRequestApi }

function TUploadDocumentsRequestApi.ToJSON: TJSONObject;
var
  DocsArr: TJSONArray;
  Doc: TDocumentUploadMetadata;
begin
  Result := TJSONObject.Create;
  Result.AddPair('authorFirstName', AuthorFirstName);
  Result.AddPair('authorLastName', AuthorLastName);
  DocsArr := TJSONArray.Create;
  for Doc in Documents do
    DocsArr.Add(Doc.ToJSON);
  Result.AddPair('documents', DocsArr);
end;

{ TCreatePatientAuthorizationApiRequest }

function TCreatePatientAuthorizationApiRequest.ToJSON: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('auditEvidence', AuditEvidence);
  Result.AddPair('hcv', Hcv);
end;

{ TDocument }

class function TDocument.FromJSON(AJson: TJSONObject): TDocument;
begin
  Result.Id          := JStr(AJson, 'id');
  Result.Content     := JStr(AJson, 'content');
  Result.ContentType := JStr(AJson, 'contentType');
  Result.MimeType    := JStr(AJson, 'mimeType');
end;

{ TDocumentMetaAuthor }

class function TDocumentMetaAuthor.FromJSON(AJson: TJSONObject): TDocumentMetaAuthor;
begin
  Result.Lanr       := JStr(AJson, 'lanr');
  Result.FirstName  := JStr(AJson, 'firstName');
  Result.LastName   := JStr(AJson, 'lastName');
  Result.MiddleName := JStr(AJson, 'middleName');
end;

{ TDocumentMeta }

class function TDocumentMeta.FromJSON(AJson: TJSONObject): TDocumentMeta;
var
  AuthorJson: TJSONObject;
begin
  Result.Id           := JStr(AJson, 'id');
  Result.Name         := JStr(AJson, 'name');
  Result.CreationTime := JStr(AJson, 'creationTime');
  Result.Category     := JStr(AJson, 'category');
  Result.MimeType     := JStr(AJson, 'mimeType');
  AuthorJson := AJson.GetValue('author') as TJSONObject;
  if Assigned(AuthorJson) then
    Result.Author := TDocumentMetaAuthor.FromJSON(AuthorJson);
end;

class function TDocumentMeta.ArrayFromJSON(AArray: TJSONArray): TArray<TDocumentMeta>;
var
  I: Integer;
begin
  SetLength(Result, AArray.Count);
  for I := 0 to AArray.Count - 1 do
    Result[I] := TDocumentMeta.FromJSON(AArray.Items[I] as TJSONObject);
end;

{ TGetPatientAuthorizationStateResponse }

class function TGetPatientAuthorizationStateResponse.FromJSON(AJson: TJSONObject): TGetPatientAuthorizationStateResponse;
begin
  Result.AuthorizationState := JStr(AJson, 'authorizationState');
end;

{ TMedicationIngredient }

class function TMedicationIngredient.FromJSON(AJson: TJSONObject): TMedicationIngredient;
begin
  Result.Name             := JStr(AJson, 'name');
  Result.StrengthValue    := JDbl(AJson, 'strengthValue');
  Result.StrengthUnit     := JStr(AJson, 'strengthUnit');
  Result.DenominatorValue := JDbl(AJson, 'denominatorValue');
  Result.DenominatorUnit  := JStr(AJson, 'denominatorUnit');
end;

class function TMedicationIngredient.ArrayFromJSON(AArray: TJSONArray): TArray<TMedicationIngredient>;
var
  I: Integer;
begin
  if not Assigned(AArray) then
  begin
    SetLength(Result, 0);
    Exit;
  end;
  SetLength(Result, AArray.Count);
  for I := 0 to AArray.Count - 1 do
    Result[I] := TMedicationIngredient.FromJSON(AArray.Items[I] as TJSONObject);
end;

{ TMedicationListItem }

class function TMedicationListItem.FromJSON(AJson: TJSONObject): TMedicationListItem;
var
  IngrArr: TJSONArray;
begin
  Result.TypeStr      := JStr(AJson, 'type');
  IngrArr := AJson.GetValue('ingredients') as TJSONArray;
  Result.Ingredients  := TMedicationIngredient.ArrayFromJSON(IngrArr);

  if Result.TypeStr = 'PZN' then
  begin
    Result.Pzn           := JStr(AJson, 'pzn');
    Result.Name          := JStr(AJson, 'name');
    Result.FormCode      := JStr(AJson, 'formCode');
    Result.NormSize      := JStr(AJson, 'normSize');
    Result.PackagingSize := JStr(AJson, 'packagingSize');
    Result.PackagingUnit := JStr(AJson, 'packagingUnit');
  end
  else if Result.TypeStr = 'FREE_TEXT' then
  begin
    Result.Text := JStr(AJson, 'text');
  end
  else if Result.TypeStr = 'COMPOUND' then
  begin
    Result.TotalQuantity := JStr(AJson, 'totalQuantity');
    Result.TotalUnit     := JStr(AJson, 'totalUnit');
    Result.FormText      := JStr(AJson, 'formText');
  end;
end;

{ TPrescriber }

class function TPrescriber.FromJSON(AJson: TJSONObject): TPrescriber;
begin
  Result.Name             := JStr(AJson, 'name');
  Result.Lanr             := JStr(AJson, 'lanr');
  Result.OrganizationName := JStr(AJson, 'organizationName');
  Result.OrganizationBsnr := JStr(AJson, 'organizationBsnr');
end;

{ TMedicationListEntry }

class function TMedicationListEntry.FromJSON(AJson: TJSONObject): TMedicationListEntry;
var
  PrescriberJson: TJSONObject;
  ItemJson: TJSONObject;
begin
  Result.PrescriptionId   := JStr(AJson, 'prescriptionId');
  Result.PrescribedOn     := JStr(AJson, 'prescribedOn');
  Result.DosageInstruction := JStr(AJson, 'dosageInstruction');
  PrescriberJson := AJson.GetValue('prescriber') as TJSONObject;
  if Assigned(PrescriberJson) then
    Result.Prescriber := TPrescriber.FromJSON(PrescriberJson);
  ItemJson := AJson.GetValue('item') as TJSONObject;
  if Assigned(ItemJson) then
    Result.Item := TMedicationListItem.FromJSON(ItemJson);
end;

class function TMedicationListEntry.ArrayFromJSON(AArray: TJSONArray): TArray<TMedicationListEntry>;
var
  I: Integer;
begin
  SetLength(Result, AArray.Count);
  for I := 0 to AArray.Count - 1 do
    Result[I] := TMedicationListEntry.FromJSON(AArray.Items[I] as TJSONObject);
end;

end.
