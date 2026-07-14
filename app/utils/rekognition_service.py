import boto3
import base64
from botocore.exceptions import ClientError

class RekognitionService:
    def __init__(self, collection_id:str, region:str ="us-east-1"):
        self.collection_id = collection_id
        self.client = boto3.client("rekognition", region_name=region)

    def ensure_collection_exists(self):
        """"Creating the face collection if it is not already present """
        try:
            self.client.create_collection(CollectionId=self.collection_id)
        except self.client.exceptions.ResourceAlreadyExistsException:
            pass # Collection already exists, no action needed
    
    def enroll_face(self,image_base64: str, external_id:str)-> str:
        """
        Store a face in the Rekognition collection
        Returns the face_id assigned by AWS
        """

        image_bytes = base64.b64decode(image_base64)
        response = self.client.index_faces(
            CollectionId=self.collection_id,
            Image={"Bytes": image_bytes},
            ExternalImageId=external_id,
            DetectionAttributes=[],
            MaxFaces=1,
            QualityFilter="AUTO"
        )

        if not response.get("FaceRecords"):
            raise ValueError("No face detected in the image")
        return response["FaceRecords"][0]["Face"]["FaceId"]
    
    def search_face(self, image_base64:str,threshold: float = 90.0)-> dict | None:
        """"
        Search for matching face in the collection
        Returns the match if confidence is above the threshold, otherwise returns None
        """

        image_bytes = base64.b64decode(image_base64)

        try:
            response = self.client.search_faces_by_image(
                CollectionId=self.collection_id,
                Image={"Bytes":image_bytes},
                MaxFaces=1,
                FaceMatchThreshold=threshold
            )
        except self.client.exceptions.InvalidParameterException:
            return None # No face detected in the image
        
        matches = response.get("FaceMatches",[])
        if not matches:
            return None
        
        best = matches[0]
        return {
            "face_id": best["Face"]["FaceId"],
            "external_id": best["Face"]["ExternalImageId"],
            "confidence": best["Similarity"]
        }
    
    def delete_face(self,face_id:str):
        """
        Delete a face from the collection
        """
        self.client.delete_faces(
            CollectionId=self.collection_id,
            FaceIds=[face_id]
        )