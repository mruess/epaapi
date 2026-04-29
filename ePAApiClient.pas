unit ePAApiClient;

{
  ePA API Client
  Basis-URL: http://localhost:8080/api
  HTTP-Bibliothek: Indy (IdHTTP)

  Verwendung:
    var Client := TEpaApiClient.Create;
    try
      var Docs := Client.GetDocuments('X123456789');
    finally
      Client.Free;
    end;
}

interface

uses
  System.SysUtils, System.Classes, System.JSON, System.NetEncoding,
  IdHTTP, IdMultipartFormData,
  ePAApiTypes;

type
  TEpaApiException = class(Exception)
  private
    FStatusCode: Integer;
  public
    constructor Create(AStatusCode: Integer; const AMessage: string);
    property StatusCode: Integer read FStatusCode;
  end;

  TEpaApiClient = class
  private
    FHttp: TIdHTTP;
    FBaseUrl: string;
    function BuildUrl(const APath: string): string;
    function DoGet(const APath: string): string;
    procedure DoGetStream(const APath: string; ADest: TStream);
    function DoPostJson(const APath, ABody: string): string;
    procedure DoDelete(const APath: string);
  public
    constructor Create(const ABaseUrl: string = 'http://localhost:8080/api');
    destructor Destroy; override;

    // GET  /patients/{kvnr}/documents
    function GetDocuments(const AKVNR: string): TArray<TDocumentMeta>;

    // POST /patients/{kvnr}/documents  (multipart/form-data)
    procedure UploadDocuments(const AKVNR: string;
      const ARequest: TUploadDocumentsRequestApi;
      const AFilePaths: TArray<string>);

    // GET  /patients/{kvnr}/documents/{id}
    function GetDocumentById(const AKVNR, AId: string): TDocument;

    // DELETE /patients/{kvnr}/documents/{id}
    procedure DeleteDocumentById(const AKVNR, AId: string);

    // GET  /patients/{kvnr}/documents/{id}/download
    procedure DownloadDocumentById(const AKVNR, AId: string;
      ADest: TStream;
      const AFilename: string = '';
      const AMode: string = 'ATTACHMENT');

    // GET  /patients/{kvnr}/authorizations
    function GetAuthorizationState(const AKVNR: string): TGetPatientAuthorizationStateResponse;

    // POST /patients/{kvnr}/authorizations
    procedure RequestAuthorization(const AKVNR: string;
      const ARequest: TCreatePatientAuthorizationApiRequest);

    // GET  /patients/{kvnr}/medications?format=PDF|HTML
    function GetEMedicationListDocument(const AKVNR, AFormat: string): TDocument;

    // GET  /patients/{kvnr}/medications/list
    function GetEMedicationList(const AKVNR: string): TArray<TMedicationListEntry>;

    // GET  /patients/{kvnr}/medications/download
    procedure DownloadEMedicationListDocument(const AKVNR, AFormat: string;
      ADest: TStream;
      const AFilename: string = '';
      const AMode: string = 'ATTACHMENT');

    property BaseUrl: string read FBaseUrl write FBaseUrl;
  end;

implementation

{ TEpaApiException }

constructor TEpaApiException.Create(AStatusCode: Integer; const AMessage: string);
begin
  inherited Create(Format('[HTTP %d] %s', [AStatusCode, AMessage]));
  FStatusCode := AStatusCode;
end;

{ TEpaApiClient }

constructor TEpaApiClient.Create(const ABaseUrl: string);
begin
  inherited Create;
  FBaseUrl := ABaseUrl;
  FHttp := TIdHTTP.Create(nil);
  FHttp.HandleRedirects := True;
  FHttp.Request.Accept := 'application/json';
  FHttp.Request.AcceptCharSet := 'UTF-8';
end;

destructor TEpaApiClient.Destroy;
begin
  FHttp.Free;
  inherited;
end;

function TEpaApiClient.BuildUrl(const APath: string): string;
begin
  Result := FBaseUrl + APath;
end;

function TEpaApiClient.DoGet(const APath: string): string;
begin
  FHttp.Request.Accept := 'application/json';
  try
    Result := FHttp.Get(BuildUrl(APath));
  except
    on E: EIdHTTPProtocolException do
      raise TEpaApiException.Create(FHttp.ResponseCode, E.Message);
  end;
end;

procedure TEpaApiClient.DoGetStream(const APath: string; ADest: TStream);
begin
  try
    FHttp.Get(BuildUrl(APath), ADest);
  except
    on E: EIdHTTPProtocolException do
      raise TEpaApiException.Create(FHttp.ResponseCode, E.Message);
  end;
end;

function TEpaApiClient.DoPostJson(const APath, ABody: string): string;
var
  ReqStream: TStringStream;
begin
  ReqStream := TStringStream.Create(ABody, TEncoding.UTF8);
  try
    FHttp.Request.ContentType := 'application/json';
    FHttp.Request.Accept      := 'application/json';
    try
      Result := FHttp.Post(BuildUrl(APath), ReqStream);
    except
      on E: EIdHTTPProtocolException do
        raise TEpaApiException.Create(FHttp.ResponseCode, E.Message);
    end;
  finally
    ReqStream.Free;
  end;
end;

procedure TEpaApiClient.DoDelete(const APath: string);
begin
  try
    FHttp.Delete(BuildUrl(APath));
  except
    on E: EIdHTTPProtocolException do
      raise TEpaApiException.Create(FHttp.ResponseCode, E.Message);
  end;
end;

{ Hilfsfunktion: URL-Segment kodieren }

function EncSeg(const S: string): string;
begin
  Result := TNetEncoding.URL.EncodeQuery(S);
end;

{ Documents }

function TEpaApiClient.GetDocuments(const AKVNR: string): TArray<TDocumentMeta>;
var
  RawJson: string;
  JsonArr: TJSONArray;
begin
  RawJson := DoGet('/patients/' + EncSeg(AKVNR) + '/documents');
  JsonArr := TJSONObject.ParseJSONValue(RawJson) as TJSONArray;
  if not Assigned(JsonArr) then
    raise TEpaApiException.Create(0, 'Unerwartetes JSON-Format in GetDocuments');
  try
    Result := TDocumentMeta.ArrayFromJSON(JsonArr);
  finally
    JsonArr.Free;
  end;
end;

procedure TEpaApiClient.UploadDocuments(const AKVNR: string;
  const ARequest: TUploadDocumentsRequestApi;
  const AFilePaths: TArray<string>);
var
  FormData: TIdMultiPartFormDataStream;
  ReqJson: TJSONObject;
  FilePath: string;
begin
  FormData := TIdMultiPartFormDataStream.Create;
  try
    ReqJson := ARequest.ToJSON;
    try
      // 'request'-Part als JSON-String mit korrektem Content-Type
      FormData.AddFormField('request', ReqJson.ToJSON, 'UTF-8', 'application/json');
    finally
      ReqJson.Free;
    end;
    for FilePath in AFilePaths do
      FormData.AddFile('files', FilePath);
    try
      FHttp.Post(BuildUrl('/patients/' + EncSeg(AKVNR) + '/documents'), FormData);
    except
      on E: EIdHTTPProtocolException do
        raise TEpaApiException.Create(FHttp.ResponseCode, E.Message);
    end;
  finally
    FormData.Free;
  end;
end;

function TEpaApiClient.GetDocumentById(const AKVNR, AId: string): TDocument;
var
  RawJson: string;
  JsonObj: TJSONObject;
begin
  RawJson := DoGet('/patients/' + EncSeg(AKVNR) + '/documents/' + EncSeg(AId));
  JsonObj := TJSONObject.ParseJSONValue(RawJson) as TJSONObject;
  if not Assigned(JsonObj) then
    raise TEpaApiException.Create(0, 'Unerwartetes JSON-Format in GetDocumentById');
  try
    Result := TDocument.FromJSON(JsonObj);
  finally
    JsonObj.Free;
  end;
end;

procedure TEpaApiClient.DeleteDocumentById(const AKVNR, AId: string);
begin
  DoDelete('/patients/' + EncSeg(AKVNR) + '/documents/' + EncSeg(AId));
end;

procedure TEpaApiClient.DownloadDocumentById(const AKVNR, AId: string;
  ADest: TStream;
  const AFilename: string;
  const AMode: string);
var
  Path: string;
begin
  Path := '/patients/' + EncSeg(AKVNR) + '/documents/' + EncSeg(AId) + '/download'
        + '?mode=' + EncSeg(AMode);
  if AFilename <> '' then
    Path := Path + '&filename=' + EncSeg(AFilename);
  DoGetStream(Path, ADest);
end;

{ Authorizations }

function TEpaApiClient.GetAuthorizationState(const AKVNR: string): TGetPatientAuthorizationStateResponse;
var
  RawJson: string;
  JsonObj: TJSONObject;
begin
  RawJson := DoGet('/patients/' + EncSeg(AKVNR) + '/authorizations');
  JsonObj := TJSONObject.ParseJSONValue(RawJson) as TJSONObject;
  if not Assigned(JsonObj) then
    raise TEpaApiException.Create(0, 'Unerwartetes JSON-Format in GetAuthorizationState');
  try
    Result := TGetPatientAuthorizationStateResponse.FromJSON(JsonObj);
  finally
    JsonObj.Free;
  end;
end;

procedure TEpaApiClient.RequestAuthorization(const AKVNR: string;
  const ARequest: TCreatePatientAuthorizationApiRequest);
var
  ReqJson: TJSONObject;
begin
  ReqJson := ARequest.ToJSON;
  try
    DoPostJson('/patients/' + EncSeg(AKVNR) + '/authorizations', ReqJson.ToJSON);
  finally
    ReqJson.Free;
  end;
end;

{ Medications }

function TEpaApiClient.GetEMedicationListDocument(const AKVNR, AFormat: string): TDocument;
var
  RawJson: string;
  JsonObj: TJSONObject;
begin
  RawJson := DoGet('/patients/' + EncSeg(AKVNR) + '/medications?format=' + EncSeg(AFormat));
  JsonObj := TJSONObject.ParseJSONValue(RawJson) as TJSONObject;
  if not Assigned(JsonObj) then
    raise TEpaApiException.Create(0, 'Unerwartetes JSON-Format in GetEMedicationListDocument');
  try
    Result := TDocument.FromJSON(JsonObj);
  finally
    JsonObj.Free;
  end;
end;

function TEpaApiClient.GetEMedicationList(const AKVNR: string): TArray<TMedicationListEntry>;
var
  RawJson: string;
  JsonArr: TJSONArray;
begin
  RawJson := DoGet('/patients/' + EncSeg(AKVNR) + '/medications/list');
  JsonArr := TJSONObject.ParseJSONValue(RawJson) as TJSONArray;
  if not Assigned(JsonArr) then
    raise TEpaApiException.Create(0, 'Unerwartetes JSON-Format in GetEMedicationList');
  try
    Result := TMedicationListEntry.ArrayFromJSON(JsonArr);
  finally
    JsonArr.Free;
  end;
end;

procedure TEpaApiClient.DownloadEMedicationListDocument(const AKVNR, AFormat: string;
  ADest: TStream;
  const AFilename: string;
  const AMode: string);
var
  Path: string;
begin
  Path := '/patients/' + EncSeg(AKVNR) + '/medications/download'
        + '?format=' + EncSeg(AFormat)
        + '&mode=' + EncSeg(AMode);
  if AFilename <> '' then
    Path := Path + '&filename=' + EncSeg(AFilename);
  DoGetStream(Path, ADest);
end;

end.
