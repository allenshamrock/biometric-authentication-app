import {useRef,useCallback,useState} from "react"

export function useWebcam (){
    const videoRef = useRef<HTMLVideoElement>(null);
    const [streaming,setStreaming] = useState(false)

    const startCamera = useCallback(async()=>{
        const stream  = await navigator.mediaDevices.getUserMedia({video:true})
        if(videoRef.current){
            videoRef.current.srcObject = stream
            videoRef.current.play()
            setStreaming(true)
        }
    },[])

    const capturePhoto = useCallback(():string=>{
        const canvas = document.createElement("canvas")
        const video = videoRef.current
        canvas.width = video?.videoWidth || 0
        canvas.height = video?.videoHeight || 0
        canvas.getContext("2d")?.drawImage(video!,0,0)
        //Returning base64 string without the data:image/png;base64, prefix
        return canvas.toDataURL("image/jpeg").split(",")[1]
    },[])

    return{videoRef,streaming,startCamera,capturePhoto}
}